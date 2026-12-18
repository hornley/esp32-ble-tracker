#include <BLEDevice.h>
#include <BLEAdvertising.h>
#include "FindCommand.h"

namespace {
constexpr char kServiceUuid[] = "CBB44291-EC02-435F-BF96-56A809BD2C17";
constexpr char kCommandUuid[] = "CBB44292-EC02-435F-BF96-56A809BD2C17";
constexpr int kBuzzerPin = 21;
portMUX_TYPE lock = portMUX_INITIALIZER_UNLOCKED;
uint8_t interval = 0;
uint32_t lastCommand = 0;

class ServerCallbacks : public BLEServerCallbacks {
  void onDisconnect(BLEServer *server) override {
    portENTER_CRITICAL(&lock);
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
    uint8_t command = static_cast<uint8_t>(value[0]);
    portENTER_CRITICAL(&lock);
    interval = command;
    lastCommand = millis();
    portEXIT_CRITICAL(&lock);
  }
};
}

void setup() {
  pinMode(kBuzzerPin, OUTPUT);
  digitalWrite(kBuzzerPin, LOW);
  Serial.begin(115200);
  BLEDevice::init("");
  BLEServer *server = BLEDevice::createServer();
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
  uint32_t now = millis();
  portENTER_CRITICAL(&lock);
  if (interval && commandExpired(now, lastCommand)) interval = 0;
  uint8_t current = interval;
  portEXIT_CRITICAL(&lock);
  digitalWrite(kBuzzerPin, current && now % (current * 100) < 100 ? HIGH : LOW);
  delay(10);
}
