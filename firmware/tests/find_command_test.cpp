#include "../ESP32BleTracker/FindCommand.h"
#include <cassert>
#include <cstdint>

int main() {
  uint8_t data[] = {0, 1};
  assert(validCommand(data, 1));
  assert(!validCommand(data, 0));
  assert(!validCommand(data, 2));
  for (int i = 0; i <= 255; ++i) {
    data[0] = i;
    assert(validCommand(data, 1) == (i <= 1));
  }
  assert(!elapsed(5999, 1000, 5000));
  assert(elapsed(6000, 1000, 5000));
  assert(elapsed(4999, UINT32_MAX, 5000));
  assert(beepInterval(-120) == 20);
  assert(beepInterval(-100) == 20);
  assert(beepInterval(-70) == 11);
  assert(beepInterval(-40) == 2);
  assert(beepInterval(0) == 2);
}
