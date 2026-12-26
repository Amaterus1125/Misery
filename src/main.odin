package misery

import "base:runtime"
import "core:fmt"
import "vendor:glfw"
import vk "vendor:vulkan"


debug_callback :: proc "system" (
	severity: vk.DebugUtilsMessageSeverityFlagsEXT,
	types: vk.DebugUtilsMessageTypeFlagsEXT,
	data: ^vk.DebugUtilsMessengerCallbackDataEXT,
	user_data: rawptr,
) -> b32 {
	context = runtime.default_context()
	fmt.eprintln("Validation:", data.pMessage)
	return false
}

main :: proc() {
	if !glfw.Init() {
		fmt.eprintln("GLFW failed to start")
		return
	}
	defer glfw.Terminate()
	
	glfw.WindowHint(glfw.CLIENT_API, glfw.NO_API)
	window := glfw.CreateWindow(1280, 720, "Misery", nil, nil)
	if window == nil {
		fmt.eprintln("Could not create window")
		return
	}
	defer glfw.DestroyWindow(window)

	vk.load_proc_addresses_global(rawptr(glfw.GetInstanceProcAddress))

	app_info := vk.ApplicationInfo {
		sType            = .APPLICATION_INFO,
		pApplicationName = "Misery",
		pEngineName      = "Misery",
		apiVersion       = vk.API_VERSION_1_3,
	}
	extensions := make([dynamic]cstring)
	defer delete(extensions)
	append(&extensions, ..glfw.GetRequiredInstanceExtensions())

	layers := make([dynamic]cstring)
	defer delete(layers)
	when ODIN_DEBUG {
		append(&layers, "VK_LAYER_KHRONOS_validation")
		append(&extensions, vk.EXT_DEBUG_UTILS_EXTENSION_NAME)
	}

	create_info := vk.InstanceCreateInfo {
		sType                   = .INSTANCE_CREATE_INFO,
		pApplicationInfo        = &app_info,
		enabledLayerCount       = u32(len(layers)),
		ppEnabledLayerNames     = raw_data(layers),
		enabledExtensionCount   = u32(len(extensions)),
		ppEnabledExtensionNames = raw_data(extensions),
	}

	instance: vk.Instance
	if vk.CreateInstance(&create_info, nil, &instance) != .SUCCESS {
		fmt.eprintln("Could not create Vulkan instance")
		return
	}
	vk.load_proc_addresses_instance(instance)
	defer vk.DestroyInstance(instance, nil)

	messenger: vk.DebugUtilsMessengerEXT
	defer if messenger != 0 {
		vk.DestroyDebugUtilsMessengerEXT(instance, messenger, nil)
	}
	when ODIN_DEBUG {
		messenger_info := vk.DebugUtilsMessengerCreateInfoEXT {
			sType           = .DEBUG_UTILS_MESSENGER_CREATE_INFO_EXT,
			messageSeverity = {.WARNING, .ERROR},
			messageType     = {.GENERAL, .VALIDATION, .PERFORMANCE},
			pfnUserCallback = debug_callback,
		}
		if vk.CreateDebugUtilsMessengerEXT(instance, &messenger_info, nil, &messenger) != .SUCCESS {
			fmt.eprintln("Could not create debug messenger")
			return
		}
	}

	count: u32
	vk.EnumeratePhysicalDevices(instance, &count, nil)
	if count == 0 {
		fmt.eprintln("No Vulkan GPU found")
		return
	}
	gpus := make([]vk.PhysicalDevice, count)
	defer delete(gpus)
	vk.EnumeratePhysicalDevices(instance, &count, raw_data(gpus))

	for gpu in gpus {
		props: vk.PhysicalDeviceProperties
		vk.GetPhysicalDeviceProperties(gpu, &props)
		name := cstring(&props.deviceName[0])
		fmt.println("GPU:", name, props.deviceType)
	}

	for !glfw.WindowShouldClose(window) {
		glfw.PollEvents()
		if glfw.GetKey(window, glfw.KEY_ESCAPE) == glfw.PRESS {
			glfw.SetWindowShouldClose(window, true)
		}
	}
}
