#include "../ESP32BleTracker/FindCommand.h"
#include <cassert>
#include <cstdint>

int main() {
  uint8_t data[] = {0, 2};
  assert(validCommand(data, 1));
  assert(!validCommand(data, 0));
  assert(!validCommand(data, 2));
  for (int i = 0; i <= 255; ++i) {
    data[0] = i;
    assert(validCommand(data, 1) == (i == 0 || (i >= 2 && i <= 20)));
  }
  assert(!commandExpired(5999, 1000));
  assert(commandExpired(6000, 1000));
  assert(commandExpired(4999, UINT32_MAX));
}
