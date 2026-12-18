#pragma once
#include <stdint.h>
#include <stddef.h>

inline bool validCommand(const uint8_t *value, size_t length) {
  return length == 1 && (value[0] == 0 || (value[0] >= 2 && value[0] <= 20));
}

inline bool commandExpired(uint32_t now, uint32_t lastCommand) {
  return now - lastCommand >= 5000;
}
