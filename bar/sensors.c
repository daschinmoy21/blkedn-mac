// sensors stats    every 2 seconds, a line with: CPU %, memory %, download and upload per second
// sensors output   where sound goes: headphones or speaker
#include <CoreAudio/CoreAudio.h>
#include <CoreFoundation/CoreFoundation.h>
#include <mach/mach.h>
#include <net/if.h>
#include <net/route.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/sysctl.h>
#include <unistd.h>

static double cpu(void) { // since the last call
  static uint64_t lastBusy, lastAll;
  host_cpu_load_info_data_t load;
  mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
  if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, (host_info_t)&load, &count)) return 0;
  uint64_t busy = (uint64_t)load.cpu_ticks[CPU_STATE_USER] + load.cpu_ticks[CPU_STATE_SYSTEM] + load.cpu_ticks[CPU_STATE_NICE];
  uint64_t all = busy + load.cpu_ticks[CPU_STATE_IDLE];
  double percent = all > lastAll ? 100.0 * (busy - lastBusy) / (all - lastAll) : 0;
  lastBusy = busy, lastAll = all;
  return percent;
}

static double memory(void) { // "Memory Used" in Activity Monitor
  vm_statistics64_data_t vm;
  mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
  uint64_t total = 0;
  size_t size = sizeof total;
  if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vm, &count)) return 0;
  sysctlbyname("hw.memsize", &total, &size, NULL, 0);
  uint64_t pages = (uint64_t)vm.internal_page_count - vm.purgeable_count + vm.wire_count + vm.compressor_page_count;
  return total ? 100.0 * pages * vm_kernel_page_size / total : 0;
}

static void network(uint64_t *in, uint64_t *out) { // through Wi-Fi and cables; a VPN's traffic goes through those too
  int names[] = {CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0};
  size_t size = 0;
  *in = *out = 0;
  if (sysctl(names, 6, NULL, &size, NULL, 0)) return;
  char *buffer = malloc(size);
  if (buffer && !sysctl(names, 6, buffer, &size, NULL, 0)) {
    for (char *at = buffer; at < buffer + size; at += ((struct if_msghdr *)at)->ifm_msglen) {
      struct if_msghdr2 *message = (struct if_msghdr2 *)at;
      char name[IF_NAMESIZE];
      if (message->ifm_type != RTM_IFINFO2 || !if_indextoname(message->ifm_index, name) || strncmp(name, "en", 2)) continue;
      *in += message->ifm_data.ifi_ibytes;
      *out += message->ifm_data.ifi_obytes;
    }
  }
  free(buffer);
}

static void printRate(double bytes) {
  if (bytes < 1e6) printf(" %.0fK", bytes / 1e3);
  else printf(bytes < 1e7 ? " %.1fM" : " %.0fM", bytes / 1e6);
}

static UInt32 audio(AudioObjectID object, AudioObjectPropertySelector selector, AudioObjectPropertyScope scope) {
  AudioObjectPropertyAddress address = {selector, scope, kAudioObjectPropertyElementMain};
  UInt32 value = 0, size = sizeof value;
  return AudioObjectGetPropertyData(object, &address, 0, NULL, &size, &value) ? 0 : value;
}

// The USB DAC my headphones are on. macOS can't tell what's plugged into one of those, so it goes by name.
static bool isBeam(AudioObjectID device) {
  AudioObjectPropertyAddress address = {kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
  CFStringRef name = NULL;
  UInt32 size = sizeof name;
  return !AudioObjectGetPropertyData(device, &address, 0, NULL, &size, &name) && name &&
         CFStringCompare(name, CFSTR("Beam"), kCFCompareCaseInsensitive) == kCFCompareEqualTo;
}

static const char *output(void) {
  AudioObjectID device = audio(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal);
  if (isBeam(device)) return "headphones";
  switch (audio(device, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal)) {
    case kAudioDeviceTransportTypeBluetooth:
    case kAudioDeviceTransportTypeBluetoothLE: return "headphones"; // macOS doesn't tell a Bluetooth speaker apart here
    case kAudioDeviceTransportTypeBuiltIn: // the headphone jack
      return audio(device, kAudioDevicePropertyDataSource, kAudioObjectPropertyScopeOutput) == 'hdpn' ? "headphones" : "speaker";
    default: return "speaker";
  }
}

int main(int argc, char **argv) {
  if (argc > 1 && !strcmp(argv[1], "output")) return puts(output()) < 0;
  uint64_t lastIn, lastOut, in, out;
  cpu(), network(&lastIn, &lastOut);
  for (;;) {
    sleep(2);
    network(&in, &out);
    printf("%.0f%% %.0f%%", cpu(), memory());
    printRate(in > lastIn ? (in - lastIn) / 2.0 : 0), printRate(out > lastOut ? (out - lastOut) / 2.0 : 0);
    putchar('\n');
    if (fflush(stdout)) return 1; // nobody's reading
    lastIn = in, lastOut = out;
  }
}
