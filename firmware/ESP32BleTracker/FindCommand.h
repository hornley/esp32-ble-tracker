#pragma once
#include <stdint.h>
#include <stddef.h>

inline bool validCommand(const uint8_t *value, size_t length) {
  return length == 1 && value[0] <= 1;
}

inline bool elapsed(uint32_t now, uint32_t since, uint32_t duration) {
  return now - since >= duration;
}

inline uint8_t beepInterval(int rssi) {
  if (rssi >= -40) return 2;
  if (rssi <= -100) return 20;
  return 2 + (-40 - rssi) * 18 / 60;
}
