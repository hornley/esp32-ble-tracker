#include <BLEDevice.h>
#include <BLEAdvertising.h>
#include "FindCommand.h"

namespace {
constexpr char kServiceUuid[] = "CBB44291-EC02-435F-BF96-56A809BD2C17";
constexpr char kCommandUuid[] = "CBB44293-EC02-435F-BF96-56A809BD2C17";
constexpr int kBuzzerPin = 21;
constexpr uint32_t kSessionDuration = 5 * 60 * 1000;
constexpr uint32_t kRssiTimeout = 3000;
portMUX_TYPE lock = portMUX_INITIALIZER_UNLOCKED;
BLEServer *server;
esp_bd_addr_t peerAddress = {};
uint16_t connectionId = 0;
bool connected = false;
bool finding = false;
bool pendingRssi = false;
bool rssiFailed = false;
uint8_t interval = 0;
uint32_t started = 0;
uint32_t requested = 0;

void gapHandler(esp_gap_ble_cb_event_t event, esp_ble_gap_cb_param_t *param) {
  if (event != ESP_GAP_BLE_READ_RSSI_COMPLETE_EVT) return;
  portENTER_CRITICAL(&lock);
  if (finding && pendingRssi && memcmp(peerAddress, param->read_rssi_cmpl.remote_addr, sizeof(peerAddress)) == 0) {
    pendingRssi = false;
    if (param->read_rssi_cmpl.status == ESP_BT_STATUS_SUCCESS && param->read_rssi_cmpl.rssi <= 0) {
      interval = beepInterval(param->read_rssi_cmpl.rssi);
    } else {
      rssiFailed = true;
    }
  }
  portEXIT_CRITICAL(&lock);
}

class ServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer *, esp_ble_gatts_cb_param_t *param) override {
    portENTER_CRITICAL(&lock);
    memcpy(peerAddress, param->connect.remote_bda, sizeof(peerAddress));
    connectionId = param->connect.conn_id;
    connected = true;
    portEXIT_CRITICAL(&lock);
  }

  void onDisconnect(BLEServer *server) override {
    portENTER_CRITICAL(&lock);
    connected = false;
    finding = false;
    pendingRssi = false;
    interval = 0;
    portEXIT_CRITICAL(&lock);
    digitalWrite(kBuzzerPin, LOW);
    server->getAdvertising()->start();
  }
};

class CommandCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *characteristic) override {
    auto value = characteristic->getValue();
    if (!validCommand(reinterpret_cast<const uint8_t *>(value.c_str()), value.length())) return;
    portENTER_CRITICAL(&lock);
    finding = connected && value[0] == 1;
    pendingRssi = false;
    rssiFailed = false;
    interval = 0;
    started = millis();
    requested = started - 1000;
    portEXIT_CRITICAL(&lock);
  }
};
}

void setup() {
  pinMode(kBuzzerPin, OUTPUT);
  digitalWrite(kBuzzerPin, LOW);
  Serial.begin(115200);
  BLEDevice::init("");
  BLEDevice::setCustomGapHandler(gapHandler);
  server = BLEDevice::createServer();
  server->setCallbacks(new ServerCallbacks());
  BLEService *service = server->createService(kServiceUuid);
  BLECharacteristic *command = service->createCharacteristic(kCommandUuid, BLECharacteristic::PROPERTY_WRITE);
  command->setCallbacks(new CommandCallbacks());
  service->start();
  BLEAdvertising *advertising = BLEDevice::getAdvertising();
  advertising->addServiceUUID(kServiceUuid);
  advertising->setScanResponse(false);
  advertising->start();
}

void loop() {
  bool readRssi = false;
  bool disconnect = false;
  esp_bd_addr_t address;
  uint16_t id;
  portENTER_CRITICAL(&lock);
  uint32_t now = millis();
  if (finding && (elapsed(now, started, kSessionDuration) || rssiFailed ||
                  (pendingRssi && elapsed(now, requested, kRssiTimeout)))) {
    finding = false;
    interval = 0;
    disconnect = connected;
  }
  if (finding && !pendingRssi && elapsed(now, requested, 1000)) {
    pendingRssi = true;
    requested = now;
    memcpy(address, peerAddress, sizeof(address));
    readRssi = true;
  }
  id = connectionId;
  uint8_t current = interval;
  portEXIT_CRITICAL(&lock);
  if (readRssi && esp_ble_gap_read_rssi(address) != ESP_OK) {
    portENTER_CRITICAL(&lock);
    rssiFailed = true;
    portEXIT_CRITICAL(&lock);
  }
  digitalWrite(kBuzzerPin, current && now % (current * 100) < 100 ? HIGH : LOW);
  if (disconnect) server->disconnect(id);
  delay(10);
}
