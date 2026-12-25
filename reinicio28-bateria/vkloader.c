// Vulkan a través del cargador Khronos de las apps (G5b): instancia, GPUs, una cola y un dispositivo. Solo enumera.
#define VK_NO_PROTOTYPES
#include <vulkan/vulkan.h>
#include <dlfcn.h>
#include <stdio.h>
int main(int c, char **v) {
  void *h = dlopen(c > 1 ? v[1] : "/Library/GPUBundles/xnu-nvg-vk/libvulkan.1.dylib", RTLD_NOW);
  if (!h) { printf("VKLOADER FAIL dlopen %s\n", dlerror()); return 2; }
  PFN_vkGetInstanceProcAddr g = (PFN_vkGetInstanceProcAddr)dlsym(h, "vkGetInstanceProcAddr");
  PFN_vkCreateInstance ci = (PFN_vkCreateInstance)g(NULL, "vkCreateInstance");
  VkApplicationInfo ai = { VK_STRUCTURE_TYPE_APPLICATION_INFO, NULL, "vkloader", 1, NULL, 0, VK_API_VERSION_1_3 };
  VkInstanceCreateInfo ii = { VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, NULL, VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR, &ai, 0, NULL, 0, NULL };
  const char *ext[] = { "VK_KHR_portability_enumeration" }; ii.enabledExtensionCount = 1; ii.ppEnabledExtensionNames = ext;
  VkInstance in; VkResult r = ci(&ii, NULL, &in);
  if (r) { ii.flags = 0; ii.enabledExtensionCount = 0; r = ci(&ii, NULL, &in); }
  if (r) { printf("VKLOADER FAIL vkCreateInstance %d\n", r); return 3; }
  PFN_vkEnumeratePhysicalDevices ep = (PFN_vkEnumeratePhysicalDevices)g(in, "vkEnumeratePhysicalDevices");
  PFN_vkGetPhysicalDeviceProperties gp = (PFN_vkGetPhysicalDeviceProperties)g(in, "vkGetPhysicalDeviceProperties");
  PFN_vkCreateDevice cd = (PFN_vkCreateDevice)g(in, "vkCreateDevice");
  PFN_vkDestroyDevice dd = (PFN_vkDestroyDevice)g(in, "vkDestroyDevice");
  PFN_vkDestroyInstance di = (PFN_vkDestroyInstance)g(in, "vkDestroyInstance");
  uint32_t n = 4; VkPhysicalDevice pd[4]; ep(in, &n, pd);
  if (!n) { printf("VKLOADER FAIL 0 GPUs\n"); return 4; }
  for (uint32_t i = 0; i < n; i++) { VkPhysicalDeviceProperties p; gp(pd[i], &p);
    printf("GPU %u: %s %04x:%04x driver 0x%x api %u.%u.%u\n", i, p.deviceName, p.vendorID, p.deviceID, p.driverVersion,
      VK_API_VERSION_MAJOR(p.apiVersion), VK_API_VERSION_MINOR(p.apiVersion), VK_API_VERSION_PATCH(p.apiVersion)); }
  float pr = 1; VkDeviceQueueCreateInfo q = { VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO, NULL, 0, 0, 1, &pr };
  VkDeviceCreateInfo dc = { VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO, NULL, 0, 1, &q, 0, NULL, 0, NULL, NULL };
  VkDevice d; r = cd(pd[0], &dc, NULL, &d);
  if (r) { printf("VKLOADER FAIL vkCreateDevice %d\n", r); return 5; }
  dd(d, NULL); di(in, NULL); printf("VKLOADER PASS %u GPU, dispositivo creado y destruido\n", n); return 0;
}
