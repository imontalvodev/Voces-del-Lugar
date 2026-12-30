// \0@oxc-project+runtime@0.160.0/helpers/esm/typeof.js
function _typeof(o) {
	"@babel/helpers - typeof";
	return _typeof = "function" == typeof Symbol && "symbol" == typeof Symbol.iterator ? function(o) {
		return typeof o;
	} : function(o) {
		return o && "function" == typeof Symbol && o.constructor === Symbol && o !== Symbol.prototype ? "symbol" : typeof o;
	}, _typeof(o);
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/toPrimitive.js
function toPrimitive(t, e) {
	if ("object" != _typeof(t) || !t) return t;
	var r;
	if ("undefined" != typeof Symbol && void 0 !== (r = t[Symbol.toPrimitive])) {
		var i = r.call(t, e || "default");
		if ("object" != _typeof(i)) return i;
		throw new TypeError("@@toPrimitive must return a primitive value.");
	}
	return ("string" === e ? String : Number)(t);
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/toPropertyKey.js
function toPropertyKey(t) {
	var i = toPrimitive(t, "string");
	return "symbol" == _typeof(i) ? i : i + "";
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/defineProperty.js
function _defineProperty(e, r, t) {
	return (r = toPropertyKey(r)) in e ? Object.defineProperty(e, r, {
		value: t,
		enumerable: !0,
		configurable: !0,
		writable: !0
	}) : e[r] = t, e;
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/checkPrivateRedeclaration.js
function _checkPrivateRedeclaration(e, t) {
	if (t.has(e)) throw new TypeError("Cannot initialize the same private elements twice on an object");
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/classPrivateFieldInitSpec.js
function _classPrivateFieldInitSpec(e, t, a) {
	_checkPrivateRedeclaration(e, t), t.set(e, a);
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/assertClassBrand.js
function _assertClassBrand(e, t, n) {
	if ("function" == typeof e ? e === t : e.has(t)) return arguments.length < 3 ? t : n;
	throw new TypeError("Private element is not present on this object");
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/classPrivateFieldSet2.js
function _classPrivateFieldSet2(s, a, r) {
	return s.set(_assertClassBrand(s, a), r), r;
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/classPrivateFieldGet2.js
function _classPrivateFieldGet2(s, a) {
	return s.get(_assertClassBrand(s, a));
}
// src/internal/native_registrations.ts
const MAX_U64 = (1n << 64n) - 1n;
var _fields = /* @__PURE__ */ new WeakMap();
/**
* A callback registration whose function pointers, context, and release
* native code in the host supplies. The first call that carries it consumes
* it.
*/
var NativeRegistration = class {
	constructor(kind, fields) {
		_defineProperty(this, "kind", void 0);
		_classPrivateFieldInitSpec(this, _fields, void 0);
		this.kind = kind;
		_classPrivateFieldSet2(_fields, this, fields);
	}
	/**
	* Takes the fields of a registration of `kind` once: null for another kind,
	* and undefined after the first take.
	*
	* @internal
	*/
	static take(value, kind) {
		if (value.kind !== kind) return null;
		const fields = _classPrivateFieldGet2(_fields, value);
		_classPrivateFieldSet2(_fields, value, void 0);
		return fields;
	}
};
/**
* Creates a native registration of `kind` from its fields in C order, and
* checks that each one is a bigint that a native pointer can hold.
*/
function nativeRegistration(kind, fields) {
	for (const [name, value] of Object.entries(fields)) {
		if (typeof value !== "bigint") throw new TypeError(`${kind}.native: ${name}: expected a bigint`);
		if (value < 0n || value > MAX_U64) throw new RangeError(`${kind}.native: ${name}: expected a bigint from 0 to 2^64-1`);
	}
	return new NativeRegistration(kind, Object.values(fields));
}
/**
* Takes the fields of a native registration for the call that the addon
* converts. Returns null when `value` isn't a native registration, and
* undefined when an earlier call took it. Throws a TypeError for a native
* registration of another kind.
*/
function takeNativeRegistration(value, kind, path) {
	if (!(value instanceof NativeRegistration)) return null;
	const fields = NativeRegistration.take(value, kind);
	if (fields === null) throw new TypeError(`${path}: expected a native ${kind} registration from ${kind}.native()`);
	return fields;
}
// src/generated_values.ts
/**
* A kind of texture that an acquired frame can have, which says what
* `AcquiredFrameHandle.withTexture()` gets.
*
* A borrowed ring's frame has the texture of its device's backend. An exported
* ring's frame has the shared texture that `RenderCapabilities.exportKind`
* names, and on some devices also the texture of the device's backend, as each
* kind's struct says.
*
* See `mln_acquired_frame_texture_kind` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/texture_8h.html).
*/
const AcquiredFrameTextureKind = {
	metal: 1,
	vulkan: 2,
	openGl: 3,
	webGl: 4,
	d3d12: 5,
	/**
	* An exported ring's IOSurface: `GpuExportKind.ioSurface`.
	*/
	ioSurface: 6,
	/**
	* An exported ring's dmabuf: `GpuExportKind.dmaBuf`.
	*/
	dmaBuf: 7,
	/**
	* An exported ring's Android hardware buffer:
	* `GpuExportKind.androidHardwareBuffer`.
	*/
	androidHardwareBuffer: 8,
	/**
	* An exported ring's DXGI shared texture: `GpuExportKind.dxgiSharedHandle`.
	*/
	dxgiSharedTexture: 9,
	/**
	* An exported ring's memory, as an opaque file descriptor:
	* `GpuExportKind.opaqueFd`.
	*/
	opaqueFd: 10
};
/**
* A maintenance action on a runtime's cache database.
*
* The cache database is the file that `RuntimeOptions.cachePath` names. It
* holds the ambient cache, meaning the resources that maps loaded, and the
* offline regions.
*
* See `mln_cache_database_operation` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const CacheDatabaseOperation = {
	/**
	* Deletes the ambient cache's resources and frees the space they used.
	* Offline regions keep their resources.
	*/
	clear: 1,
	/**
	* Keeps the ambient cache's resources, but makes them stale: maps check each
	* one with the server when they next use it, and show it meanwhile unless the
	* server requires checking it first. Offline regions keep their resources as
	* they are.
	*/
	invalidate: 2,
	/**
	* Compacts the whole database file to free the disk space that it no longer
	* uses.
	*/
	pack: 3,
	/**
	* Deletes the whole database, offline regions included, and starts an empty
	* one.
	*/
	reset: 4
};
/**
* Converts this `Camera` to `CameraOptions` that set each of its members.
*/
function cameraToOptions(camera) {
	return {
		center: camera.center,
		centerAltitude: camera.centerAltitude,
		focus: camera.focus,
		zoom: camera.zoom,
		bearing: camera.bearing,
		pitch: camera.pitch,
		roll: camera.roll,
		fieldOfView: camera.fieldOfView
	};
}
/**
* The camera axis that reached a notch.
*
* See `mln_camera_axis` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const CameraAxis = {
	zoom: 0,
	bearing: 1,
	pitch: 2
};
/**
* Whether a camera change jumps or animates.
*
* See `mln_camera_change_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const CameraChangeMode = {
	immediate: 0,
	animated: 1
};
/**
* A part of the camera that a gesture moves, as `GestureOptions` names it.
*
* A part that a limit holds, such as the zoom at its maximum, still reports
* that the gesture moves it. A zoom, a rotation, or a tilt about a screen point
* also moves the center to keep the point in place, but reports only its own
* part.
*
* See `mln_camera_change_part_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const CameraChangePartFlag = {
	/**
	* The center moves with the map's content, as a drag moves it.
	*/
	pan: 1,
	zoom: 2,
	bearing: 4,
	pitch: 8
};
/**
* What moved the camera.
*
* See `mln_camera_change_source` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const CameraChangeSource = {
	/**
	* A camera command outside a gesture, or the map itself, as when a resize
	* keeps the camera within its bounds.
	*/
	command: 0,
	/**
	* A gesture that a gesture recognizer recognized.
	*/
	gesture: 1,
	/**
	* The glide and snap after a gesture recognizer's gesture.
	*/
	momentum: 2
};
/**
* What moved the camera to a notch.
*
* See `mln_camera_notch_source` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const CameraNotchSource = {
	/**
	* Active gesture input, including a wheel or key step.
	*/
	active: 0,
	/**
	* A glide, spring or snap after release.
	*/
	momentum: 1
};
/**
* How a camera change ended.
*
* A change that ends in more than one way reports
* `CameraTransitionOutcome.cancelled` if any of it was cancelled, and otherwise
* `CameraTransitionOutcome.replaced` if any of it was replaced.
*
* See `mln_camera_transition_outcome` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const CameraTransitionOutcome = {
	/**
	* The camera finished the change.
	*/
	completed: 0,
	/**
	* `MapHandle.cancelCameraTransitions()`, a gesture that a gesture recognizer
	* begins or cancels, `MapHandle.setFreeCameraOptions()`, or a resize or a
	* change of the map's padding that moved the camera back inside its bounds
	* stopped the change. A command that fails before it moves the camera also
	* reports this.
	*/
	cancelled: 1,
	/**
	* The map closed before the change ended.
	*/
	closed: 2,
	/**
	* A later camera change set every field that a part of the change was still
	* animating, so that part stopped. Its other parts keep animating, and the
	* change reports this outcome when they end, unless one was cancelled.
	*
	* A later change that sets only some of those fields leaves the change
	* animating the rest. A fly's center and zoom count as one field, and so do
	* an anchored change's center and the fields that the anchor holds in place.
	*/
	replaced: 3
};
/**
* How a camera command moves the camera.
*
* See `mln_camera_update_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const CameraUpdateMode = {
	/**
	* Moves the camera at once.
	*/
	jump: 0,
	/**
	* Animates the camera straight to the target.
	*/
	ease: 1,
	/**
	* Zooms out, travels to the target, and zooms back in.
	*/
	fly: 2
};
/**
* How a graphics API's clip space holds depth.
*
* See `mln_clip_depth_range` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const ClipDepthRange = {
	/**
	* Clip z runs from 0 to w, as in Metal, Vulkan, WebGPU, Direct3D, and OpenGL
	* with `glClipControl(GL_LOWER_LEFT, GL_ZERO_TO_ONE)`.
	*/
	zeroToOne: 1,
	/**
	* Clip z runs from -w to w, as in OpenGL by default.
	*/
	negativeOneToOne: 2
};
/**
* How the map keeps the camera within the world or within its bounds.
*
* See `mln_constrain_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const ConstrainMode = {
	none: 0,
	/**
	* Keeps the world filling the view from top to bottom.
	*/
	heightOnly: 1,
	/**
	* Keeps the world filling the view in both directions.
	*/
	widthAndHeight: 2,
	/**
	* Keeps the whole view inside the bounds from `MapHandle.setOptions()`.
	*/
	screen: 3
};
/**
* What shows a D3D12 composition swap chain.
*
* See `mln_d3d12_composition_kind` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const D3d12CompositionKind = {
	/**
	* An `IDCompositionVisual`, whose content the session sets to its swap chain.
	*/
	visual: 1,
	/**
	* A XAML `SwapChainPanel`'s `ISwapChainPanelNative`, of WinUI or UWP, whose
	* swap chain the session sets.
	*/
	swapChainPanel: 2
};
/**
* A format of depth and stencil textures, as a bit in a set.
*
* See `mln_depth_stencil_format_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const DepthStencilFormatFlag = {
	/**
	* 24-bit normalized depth and 8-bit stencil: VK_FORMAT_D24_UNORM_S8_UINT,
	* MTLPixelFormatDepth24Unorm_Stencil8, GL_DEPTH24_STENCIL8, or
	* WGPUTextureFormat_Depth24PlusStencil8 (`depth24plus-stencil8`).
	*/
	depth24Stencil8: 1,
	/**
	* 32-bit float depth and 8-bit stencil: VK_FORMAT_D32_SFLOAT_S8_UINT,
	* MTLPixelFormatDepth32Float_Stencil8, GL_DEPTH32F_STENCIL8, or
	* WGPUTextureFormat_Depth32FloatStencil8 (`depth32float-stencil8`).
	*/
	depth32FloatStencil8: 2
};
/**
* How a frame demand behaves.
*
* Without flags, a demand draws a frame when the map changed since the last
* one, and otherwise finishes with `RenderResult.noUpdate`. A map attached to a
* surface target shows each frame that it draws.
*
* See `mln_frame_demand_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const FrameDemandFlag = {
	/**
	* Draws a frame even when nothing changed since the last one. It can't be
	* combined with `FrameDemandFlag.waitForUpdate`.
	*/
	force: 1,
	/**
	* When the map has nothing new to draw, waits for its next update instead of
	* finishing with `RenderResult.noUpdate`.
	*/
	waitForUpdate: 4
};
/**
* The point that a gesture's zoom or rotation holds in place. An `GestureDelta`
* or `GestureFling` carries its own anchor instead.
*
* See `mln_gesture_anchor` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
*/
const GestureAnchor = {
	/**
	* The gesture's focal point: pointer position, pinch midpoint, or press.
	*/
	focalPoint: 0,
	/**
	* The camera's center, where the camera's focus places it in the visible
	* area.
	*/
	cameraCenter: 1
};
/**
* What a single-pointer drag does once the pointer crosses its slop.
*
* See `mln_gesture_drag_action` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
*/
const GestureDragAction = {
	/**
	* Pans the map, unless held modes override it.
	*/
	pan: 0,
	/**
	* Never starts a single-pointer drag; taps, long presses, and any gestures
	* opted into via `GesturePointerFlag` (pinch, double-tap drag) still run.
	*/
	none: 1,
	/**
	* Sideways turns the map and up and down tilts it.
	*/
	rotate: 2,
	/**
	* Draws a box that the map zooms to when the pointer lifts.
	*/
	boxZoom: 3,
	/**
	* Holds the drag when the pointer crosses its slop and reports `GestureEvent
	* & { kind: "dragPending" }` until the host sends `GestureInput & { kind:
	* "dragDecision" }` (which may also arrive before the pointer crosses its
	* slop). `GesturePointerFlag.allowTapDrag` still takes precedence over
	* `drag_action`. Assign each deferred press a fresh pointer `id` while an
	* earlier press's decision may still arrive.
	*/
	defer: 4
};
/**
* What held keys select for `GestureDragAction.pan` drags and double taps
* (`GestureInput & { kind: "modes" }`). A drag reads the modes when it crosses
* slop (or when `GestureInput & { kind: "dragDecision" }` resolves a pending
* drag to `GestureDragAction.pan`) and keeps them until it ends, and a double
* tap when it lifts; rotating wins over a box zoom.
*
* See `mln_gesture_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
*/
const GestureMode = {
	/**
	* Sideways turns the map and up and down tilts it.
	*/
	rotate: 1,
	/**
	* Draws a box that the map zooms to when the pointer lifts.
	*/
	boxZoom: 2,
	/**
	* A double tap zooms out instead of in.
	*/
	zoomOut: 4
};
/**
* When a gesture recognizer next needs an `GestureInput & { kind: "tick" }`.
*
* See `mln_gesture_next_tick` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
*/
const GestureNextTick = {
	/**
	* Not until the next input.
	*/
	none: 0,
	/**
	* Every display frame while a discrete delta eases.
	*/
	frame: 1,
	/**
	* At `next_tick_ms`, on the inputs' clock: when a press becomes a long press,
	* a pending tap confirms as a single tap, or idle deltas end.
	*/
	at: 2
};
/**
* Per-pointer gesture capabilities on `GestureInput & { kind: "pointerDown" }`.
*
* See `mln_gesture_pointer_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
*/
const GesturePointerFlag = {
	/**
	* May join a two-pointer pinch, twist, or tilt (independent of drag_action).
	*/
	allowPinch: 1,
	/**
	* May start a double-tap drag (quick zoom) when pressed right after a tap
	* (takes precedence over drag_action, including `GestureDragAction.none`).
	*/
	allowTapDrag: 2,
	/**
	* A double tap by this pointer zooms out instead of in.
	*/
	zoomOut: 4
};
/**
* How pan, fling, and anchored zoom gestures move the camera on a globe.
*
* See `mln_globe_pan_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const GlobePanMode = {
	/**
	* Holds the camera's bearing fixed while panning and zooming, stopping at the
	* poles.
	*/
	turntable: 0,
	/**
	* Turns the planet freely in 3D like a trackball, turning the bearing with
	* the planet and crossing the poles when the bearing limit allows free
	* bearing at the current zoom.
	*/
	trackball: 1
};
/**
* A way to share a texture's memory with another API or process.
*
* See `mln_gpu_export_kind` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const GpuExportKind = {
	/**
	* The texture isn't shared.
	*/
	none: 0,
	/**
	* An `IOSurfaceRef`.
	*/
	ioSurface: 1,
	/**
	* A Linux dmabuf, as file descriptors with a DRM format and modifier.
	*/
	dmaBuf: 2,
	/**
	* An `AHardwareBuffer*`.
	*/
	androidHardwareBuffer: 3,
	/**
	* A DXGI shared texture's NT handle.
	*/
	dxgiSharedHandle: 4,
	/**
	* A Vulkan or OpenGL opaque memory file descriptor.
	*/
	opaqueFd: 5
};
/**
* A way to share a texture's memory, as a bit in a set.
*
* See `mln_gpu_export_kind_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const GpuExportKindFlag = {
	ioSurface: 1,
	dmaBuf: 2,
	androidHardwareBuffer: 4,
	dxgiSharedHandle: 8,
	opaqueFd: 16
};
/**
* Which of several GPUs a device renders on.
*
* See `mln_gpu_power_preference` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gpu__device_8h.html).
*/
const GpuPowerPreference = {
	/**
	* The GPU that draws the least power, such as an integrated one.
	*/
	lowPower: 1,
	/**
	* The fastest GPU, such as a discrete one.
	*/
	highPerformance: 2
};
/**
* How one side waits for the other's GPU work on a shared texture.
*
* A sync file descriptor or an OpenGL fence signals once, so when
* `AcquiredFrameHandle.release()` succeeds, the session takes the one you pass.
* A Vulkan timeline semaphore, Metal shared event, or D3D12 fence counts up
* with each frame, so the one you pass stays yours. Keep it valid until a
* detach or release of the session completes.
*
* See `mln_gpu_sync_kind` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const GpuSyncKind = {
	/**
	* The work has already finished, so there is nothing to wait for.
	*/
	cpuComplete: 0,
	/**
	* `handle` is a `GLsync` in the session's share group.
	*/
	openGlFence: 1,
	/**
	* The work was submitted to the queue that both sides share, so work
	* submitted to that queue later runs after it.
	*/
	queueOrder: 2,
	/**
	* `handle` is a `VkSemaphore`. Wait until it reaches `value`.
	*/
	vulkanTimelineSemaphore: 3,
	/**
	* `handle` is a sync file descriptor. A descriptor of -1, as Vulkan exports
	* for a semaphore that has already signaled, counts as
	* `GpuSyncKind.cpuComplete`.
	*/
	syncFd: 4,
	/**
	* `handle` is an `MTLSharedEvent`. Wait until it reaches `value`.
	*/
	metalSharedEvent: 5,
	/**
	* `handle` is a shared Windows handle to an `ID3D12Fence`. Wait until it
	* reaches `value`.
	*/
	d3d12Fence: 6
};
/**
* A GPU sync kind, as a bit in a set.
*
* See `mln_gpu_sync_kind_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const GpuSyncKindFlag = {
	cpuComplete: 1,
	openGlFence: 2,
	queueOrder: 4,
	vulkanTimelineSemaphore: 8,
	syncFd: 16,
	metalSharedEvent: 32,
	d3d12Fence: 64
};
/**
* The part of the library that logged a message.
*
* See `mln_log_event` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/logging_8h.html).
*/
const LogEvent = {
	general: 0,
	setup: 1,
	parseStyle: 3,
	parseTile: 4,
	render: 5,
	style: 6,
	database: 7,
	httpRequest: 8,
	sprite: 9,
	image: 10,
	graphicsBackend: 11,
	crash: 14,
	glyph: 15,
	timing: 16
};
/**
* The severity of a log message.
*
* See `mln_log_severity` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/logging_8h.html).
*/
const LogSeverity = {
	info: 1,
	warning: 2,
	error: 3
};
/**
* A log severity, as a bit in a set.
*
* See `mln_log_severity_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/logging_8h.html).
*/
const LogSeverityFlag = {
	info: 2,
	warning: 4,
	error: 8,
	/**
	* The severities logged on a background thread until
	* `setLogAsyncSeverityMask()` changes them.
	*/
	default: 6,
	all: 14
};
/**
* Why a map failed to load a style.
*
* See `mln_map_load_error` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const MapLoadError = {
	unknown: 0,
	/**
	* The style document isn't a valid style.
	*/
	styleParse: 1,
	/**
	* The style's request failed, such as with a 404 or a missing file.
	*/
	styleLoad: 2
};
/**
* When a map renders.
*
* See `mln_map_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const MapMode = {
	/**
	* Renders whenever the map changes.
	*/
	continuous: 0,
	/**
	* Renders only when `MapHandle.requestStillImage()` asks for an image.
	*/
	static: 1,
	/**
	* Renders still images of single tiles, as `MapMode.static` does.
	*/
	tile: 2
};
/**
* How the library decides whether it may use the network.
*
* See `mln_network_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const NetworkMode = {
	/**
	* Follows operating-system network reachability while a runtime is alive,
	* assuming online when the platform cannot report it.
	*/
	automatic: 1,
	/**
	* Permits network requests regardless of operating-system reachability.
	*/
	online: 2,
	/**
	* Disables network requests regardless of operating-system reachability.
	*/
	offline: 3
};
/**
* Whether the library may use the network.
*
* See `mln_network_status` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const NetworkStatus = {
	online: 1,
	offline: 2
};
/**
* The screen direction that north points to when the bearing is 0. In a
* registered projection, the direction that its y axis points to.
*
* See `mln_north_orientation` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const NorthOrientation = {
	up: 0,
	right: 1,
	down: 2,
	left: 3
};
/**
* Whether an offline region is downloading.
*
* See `mln_offline_region_download_state` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const OfflineRegionDownloadState = {
	inactive: 0,
	active: 1
};
/**
* The OpenGL API that a context renders with.
*
* See `mln_open_gl_client_api` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const OpenGlClientApi = {
	unspecified: 0,
	gl: 1,
	gles: 2
};
/**
* An OpenGL context platform, as a bit in a set.
*
* See `mln_open_gl_context_provider_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
const OpenGlContextProviderFlag = {
	wgl: 1,
	egl: 2,
	webGl: 4
};
/**
* What a change to the map's padding keeps in place.
*
* See `mln_padding_keep` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const PaddingKeep = {
	/**
	* The center's location, which moves with the focal point, so what the camera
	* looks at stays in the middle of what the user can see, as when a keyboard
	* or a sheet opens.
	*/
	center: 0,
	/**
	* The picture at the new focal point: the location drawn there, over terrain
	* that clamps the center the ground drawn there, becomes the center and stays
	* where it is on the screen, as when a panel slides over a place the user is
	* looking at. An unpitched flat map keeps what it draws at the center's
	* height in place too; what draws above or below it, and the rest of the
	* picture in a pitched view or on the globe, shifts with the perspective.
	* Where the new focal point shows no location, as in the sky of a pitched
	* view or in the space around the globe, and while an animation moves the
	* center along its own path, as a flight does, the center stays where it is.
	*/
	picture: 1
};
/**
* How urgently the map needs a tile.
*
* See `mln_plugin_tile_necessity` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/plugin__source_8h.html).
*/
const PluginTileNecessity = {
	required: 0,
	optional: 1
};
/**
* What kind of device a pointer is.
*
* See `mln_pointer_kind` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
*/
const PointerKind = {
	mouse: 0,
	/**
	* Touches use `touch_slop` and may track multiple simultaneous pointers.
	*/
	touch: 1,
	pen: 2
};
/**
* A geographic pole.
*
* See `mln_pole` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const Pole = {
	north: 0,
	south: 1
};
const QueueLock = { 
/**
* Creates a native registration from a native function pointer for
* each callback, and an optional context and release. The binding
* copies them into the C descriptor unchanged. The first call that
* carries the registration consumes it: native code releases the
* context of a call that it accepts, and the binding releases it for
* any other call. A later call throws a `MaplibreError` with the
* invalid-state status.
*/
native(fields) {
	return nativeRegistration("QueueLock", {
		lock: fields.lock,
		unlock: fields.unlock,
		userData: fields.userData ?? 0n,
		releaseUserData: fields.releaseUserData ?? 0n
	});
} };
/**
* What `MapHandle.abandonTarget()` did with the target's graphics objects.
*
* See `mln_render_abandon_disposition` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const RenderAbandonDisposition = {
	clean: 0,
	/**
	* It kept some objects that it couldn't destroy safely. They stay allocated
	* until the process exits.
	*/
	quarantined: 1
};
/**
* A render backend.
*
* See `mln_render_backend` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
const RenderBackend = {
	metal: 1,
	vulkan: 2,
	openGl: 3,
	webGpu: 4,
	/**
	* D3D12, on Windows. It compiles its shaders at run time with DXC,
	* `dxcompiler.dll` 1.8.2502 or later, which it loads from its own directory,
	* where its packages put it, or else from the DLL search path. Without it,
	* the library renders on another backend.
	*/
	d3d12: 5
};
/**
* A render backend, as a bit in a set.
*
* See `mln_render_backend_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
const RenderBackendFlag = {
	metal: 1,
	vulkan: 2,
	openGl: 4,
	webGpu: 8,
	d3d12: 16
};
/**
* Something that an attached render target can do.
*
* See `mln_render_capability_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const RenderCapabilityFlag = {
	/**
	* `MapHandle.acquireFrame()` can take the frames it renders.
	*/
	frameAcquisition: 1,
	/**
	* `MapHandle.readTexture()` can copy its texture to memory.
	*/
	readback: 2,
	/**
	* It shows frames on a surface.
	*/
	presentation: 4
};
/**
* The thread that runs a map's graphics work.
*
* See `mln_render_driver_kind` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const RenderDriverKind = {
	/**
	* A library thread.
	*/
	coreWorker: 1,
	/**
	* Your thread, when it calls `MapHandle.serviceDriverWork()`.
	*/
	callerGraphicsThread: 2
};
/**
* Whether a frame drew the map complete, or lacked resources that are still
* loading.
*
* See `mln_render_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const RenderMode = {
	partial: 0,
	full: 1
};
/**
* How a frame demand finished.
*
* See `mln_render_result` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const RenderResult = {
	rendered: 0,
	/**
	* The map had nothing new to draw.
	*/
	noUpdate: 1,
	/**
	* The target couldn't take a frame, such as while a window is hidden or
	* destroyed, or after `MapHandle.releaseTarget()`. Demand a frame again
	* later.
	*/
	targetNotReady: 2,
	/**
	* A later demand with the same flags replaced this one.
	*/
	superseded: 3,
	/**
	* Rendering failed, and `MapHandle.getRenderFailure()` reports why. Once
	* `MapHandle.detachTarget()` completes or `MapHandle.abandonTarget()`
	* returns, you can attach a new target.
	*/
	failed: 4
};
/**
* Where a map's render target is in its life.
*
* See `mln_render_state` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const RenderState = {
	attaching: 1,
	attached: 2,
	detaching: 3,
	detached: 4,
	failed: 5,
	abandoned: 6
};
/**
* A render target kind, as a bit in a set.
*
* See `mln_render_target_kind_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const RenderTargetKindFlag = {
	offscreen: 1,
	metalLayer: 2,
	win32Window: 4,
	xlibWindow: 8,
	waylandSurface: 16,
	androidWindow: 32,
	ohosWindow: 64,
	vulkanSurface: 512,
	openGlSurface: 1024,
	metalBorrowedTextures: 2048,
	vulkanBorrowedTextures: 4096,
	openGlBorrowedTextures: 8192,
	exportedRing: 32768,
	webCanvas: 65536,
	d3d12BorrowedTextures: 131072,
	d3d12Composition: 262144,
	webGlBorrowedTextures: 524288
};
/**
* Why a resource request failed.
*
* See `mln_resource_error_reason` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const ResourceErrorReason = {
	/**
	* A reason that no other value names.
	*/
	other: 0,
	notFound: 1,
	/**
	* The server reported an error.
	*/
	server: 2,
	/**
	* The server couldn't be reached.
	*/
	connection: 3,
	rateLimit: 4
};
/**
* The kind of a resource that the library loads.
*
* See `mln_resource_kind` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const ResourceKind = {
	unknown: 0,
	style: 1,
	source: 2,
	tile: 3,
	glyphs: 4,
	spriteImage: 5,
	spriteJson: 6,
	image: 7,
	/**
	* A file that a plugin layer type's resource property names.
	*/
	plugin: 8
};
/**
* A resource kind, as a bit in a set.
*
* See `mln_resource_kind_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const ResourceKindFlag = {
	unknown: 1,
	style: 2,
	source: 4,
	tile: 8,
	glyphs: 16,
	spriteImage: 32,
	spriteJson: 64,
	image: 128,
	plugin: 256,
	all: 511
};
/**
* Where a request may load its resource from.
*
* See `mln_resource_loading_method` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const ResourceLoadingMethod = {
	/**
	* The cache or the network.
	*/
	all: 0,
	cacheOnly: 1,
	networkOnly: 2
};
/**
* The priority of a resource request.
*
* See `mln_resource_priority` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const ResourcePriority = {
	regular: 0,
	low: 1
};
/**
* The outcome of a resource request.
*
* See `mln_resource_response_status` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const ResourceResponseStatus = {
	ok: 0,
	error: 1,
	/**
	* The resource exists and is empty.
	*/
	noContent: 2,
	/**
	* The earlier copy that the request's `prior_` fields describe is current.
	*/
	notModified: 3,
	/**
	* Hands the request back to the library to load as usual. The response's
	* other members don't matter.
	*/
	passThrough: 4
};
/**
* Whether the library keeps a loaded resource in its cache.
*
* See `mln_resource_storage_policy` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const ResourceStoragePolicy = {
	permanent: 0,
	volatile: 1
};
/**
* Whether a request loads a resource for a map or an offline region.
*
* See `mln_resource_usage` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const ResourceUsage = {
	online: 0,
	offline: 1
};
/**
* An event type, as a bit in a set.
*
* See `mln_runtime_event_flag` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const RuntimeEventFlag = {
	none: 0n,
	mapCameraWillChange: 2n,
	mapCameraIsChanging: 4n,
	mapCameraDidChange: 8n,
	mapStyleLoaded: 16n,
	mapLoadingStarted: 32n,
	mapLoadingFinished: 64n,
	mapLoadingFailed: 128n,
	mapIdle: 256n,
	mapRenderError: 512n,
	mapRenderFrameStarted: 1024n,
	mapRenderFrameFinished: 2048n,
	mapRenderMapStarted: 4096n,
	mapRenderMapFinished: 8192n,
	mapStyleImageMissing: 16384n,
	mapTileAction: 32768n,
	mapSourceChanged: 65536n,
	offlineRegionStatusChanged: 131072n,
	offlineRegionResponseError: 262144n,
	mapGlyphsRequested: 524288n,
	mapGlyphsLoaded: 1048576n,
	mapGlyphsError: 2097152n,
	mapSpriteRequested: 4194304n,
	mapSpriteLoaded: 8388608n,
	mapSpriteError: 16777216n,
	mapCameraNotch: 33554432n,
	mapCameraMotionChanged: 67108864n,
	allMapEvents: 133824510n,
	allRuntimeEvents: 393216n,
	all: 134217726n
};
/**
* The kind of handle that raised an event.
*
* See `mln_runtime_event_source_type` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const RuntimeEventSourceType = {
	runtime: 0,
	map: 1
};
/**
* The kind of an event.
*
* Only maps in `MapMode.continuous` raise
* `RuntimeEventType.mapLoadingFinished`, `RuntimeEventType.mapIdle`, and the
* render frame and render map events. Offline region events come only for the
* regions and types that an `OfflineRegionUpdate` selects.
*
* See `mln_runtime_event_type` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const RuntimeEventType = {
	mapCameraWillChange: 1,
	mapCameraIsChanging: 2,
	mapCameraDidChange: 3,
	mapStyleLoaded: 4,
	/**
	* The map started to load a style.
	*/
	mapLoadingStarted: 5,
	/**
	* The map loaded its style and everything that the current view needs, and
	* rendered the result.
	*/
	mapLoadingFinished: 6,
	/**
	* The map failed to load a style.
	*/
	mapLoadingFailed: 7,
	/**
	* The map rendered a complete frame and has nothing left to load, animate, or
	* redraw.
	*/
	mapIdle: 8,
	/**
	* Rendering a frame failed on the GPU, as when the device runs out of memory
	* or the driver rejects a shader. The frame shows what did render. A map in
	* `MapMode.continuous` raises it once for a run of failed frames, and renders
	* again shortly in case the failure passes.
	*/
	mapRenderError: 9,
	mapRenderFrameStarted: 10,
	mapRenderFrameFinished: 11,
	mapRenderMapStarted: 12,
	mapRenderMapFinished: 13,
	/**
	* The style uses an image that it doesn't have.
	*/
	mapStyleImageMissing: 14,
	/**
	* A tile moved to another step of loading.
	*/
	mapTileAction: 15,
	/**
	* A source in the style changed, such as when its TileJSON loads.
	*/
	mapSourceChanged: 16,
	offlineRegionStatusChanged: 17,
	/**
	* A resource that the region needs failed to download.
	*/
	offlineRegionResponseError: 18,
	mapGlyphsRequested: 19,
	mapGlyphsLoaded: 20,
	mapGlyphsError: 21,
	mapSpriteRequested: 22,
	mapSpriteLoaded: 23,
	mapSpriteError: 24,
	/**
	* A gesture or its momentum reached or crossed a notch. An axis reports at
	* most once every 50 ms. A gesture starting on a notch must leave it and come
	* back before reporting it.
	*/
	mapCameraNotch: 25,
	/**
	* Whether a gesture or animated camera transition is in progress changed.
	*/
	mapCameraMotionChanged: 26
};
/**
* The result of a call or of asynchronous work.
*
* See `mln_status` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
const Status = {
	ok: 0,
	/**
	* An argument is invalid, such as malformed JSON or a value out of range.
	*/
	invalidArgument: -1,
	/**
	* The call doesn't fit the current state, such as removing a source that a
	* layer still uses.
	*/
	invalidState: -2,
	/**
	* The call came from a thread that can't make it.
	*/
	wrongThread: -3,
	/**
	* The platform, the build, or the render target lacks the feature.
	*/
	unsupported: -4,
	/**
	* The library or the platform hit an error, such as a failed graphics driver
	* call.
	*/
	nativeError: -5,
	/**
	* The work stopped before it finished, such as when its handle was released.
	*/
	cancelled: -6,
	/**
	* Another call is still using the same object.
	*/
	busy: -7,
	/**
	* The render target can't be drawn to anymore.
	*/
	targetLost: -8,
	/**
	* Nothing has the given ID.
	*/
	notFound: -10,
	/**
	* Something already has the given ID.
	*/
	alreadyExists: -11
};
/**
* The type of a style expression's result, or of the items of an array result.
*
* See `mln_style_expression_type_kind` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style__expression_8h.html).
*/
const StyleExpressionTypeKind = {
	/**
	* Any type.
	*/
	value: 0,
	number: 1,
	string: 2,
	boolean: 3,
	color: 4,
	object: 5,
	formatted: 6,
	image: 7,
	padding: 8,
	variableAnchorOffsetCollection: 9,
	array: 10
};
/**
* How an image stretches to fit text along one axis.
*
* See `mln_style_image_text_fit` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
*/
const StyleImageTextFit = {
	stretchOrShrink: 0,
	stretchOnly: 1,
	proportional: 2
};
/**
* Whether a layer shows.
*
* See `mln_style_layer_visibility` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
*/
const StyleLayerVisibility = {
	visible: 0,
	none: 1
};
/**
* How a raster DEM tile encodes elevation in its colors.
*
* See `mln_style_raster_dem_encoding` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/plugin__source_8h.html).
*/
const StyleRasterDemEncoding = {
	mapbox: 0,
	terrarium: 1
};
/**
* Whether a tileset counts tile rows from the north (XYZ) or the south (TMS).
*
* See `mln_style_tile_scheme` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/plugin__source_8h.html).
*/
const StyleTileScheme = {
	xyz: 0,
	tms: 1
};
/**
* How far the skirts that hide the cracks between terrain tiles reach down.
*
* See `mln_terrain_skirt_length` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const TerrainSkirtLength = {
	/**
	* Far enough to hide the cracks.
	*/
	auto: 0,
	/**
	* No skirts, so they don't show through translucent layers over the terrain.
	*/
	none: 1
};
/**
* A step in loading a tile.
*
* See `mln_tile_operation` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
const TileOperation = {
	requestedFromCache: 0,
	requestedFromNetwork: 1,
	loadFromNetwork: 2,
	loadFromCache: 3,
	startParse: 4,
	endParse: 5,
	error: 6,
	cancelled: 7
};
/**
* The fields that `MapHandle.getLocationInfo()` computes.
*
* See `mln_view_location_info_field` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/view_8h.html).
*/
const ViewLocationInfoField = {
	/**
	* Whether the globe hides the location from the camera.
	*/
	occluded: 1,
	/**
	* Height of the terrain that the map drew, in meters above sea level with the
	* terrain's exaggeration. Present in the result's `fields` only when
	* requested and the map drew terrain at the location.
	*/
	terrainElevation: 2,
	/**
	* Horizontal ground meters per logical screen pixel at the zoom.
	*/
	metersPerPixel: 4,
	/**
	* Where true geographic North points on screen, ignoring pitch.
	*/
	northDirection: 8
};
/**
* The queue family that a borrowed image goes to after each frame.
*
* With `VulkanImageOwner.external` or `VulkanImageOwner.foreign`, acquire the
* image on your side before you read it. You don't need to release it back.
*
* See `mln_vulkan_image_owner` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const VulkanImageOwner = {
	/**
	* The image stays with the queue family of the device's queue.
	*/
	graphicsQueue: 0,
	/**
	* Each frame releases the image to VK_QUEUE_FAMILY_EXTERNAL.
	*/
	external: 1,
	/**
	* Each frame releases the image to VK_QUEUE_FAMILY_FOREIGN_EXT.
	*/
	foreign: 2
};
const Wake = { 
/**
* Creates a native registration from a native function pointer for
* each callback, and an optional context and release. The binding
* copies them into the C descriptor unchanged. The first call that
* carries the registration consumes it: native code releases the
* context of a call that it accepts, and the binding releases it for
* any other call. A later call throws a `MaplibreError` with the
* invalid-state status.
*/
native(fields) {
	return nativeRegistration("Wake", {
		callback: fields.callback,
		userData: fields.userData ?? 0n,
		releaseUserData: fields.releaseUserData ?? 0n
	});
} };
/**
* The most notch grids on one axis.
*
* See `MLN_CAMERA_AXIS_NOTCH_CAPACITY` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const CAMERA_AXIS_NOTCH_CAPACITY = 8;
/**
* The size of a diagnostic message in bytes, with its terminator.
*
* See `MLN_DIAGNOSTIC_MESSAGE_CAPACITY` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
const DIAGNOSTIC_MESSAGE_CAPACITY = 4096;
/**
* The token of the frame results of the demands of a map's frame pacing, which
* `MapHandle.setFramePacing()` sets. Your own demands can't use it.
*
* See `MLN_FRAME_DEMAND_TOKEN_PACED` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const FRAME_DEMAND_TOKEN_PACED = 18446744073709551614n;
/**
* The token of the frame results of the demand that a map holds for an image of
* `MapHandle.requestStillImage()`, which says how that demand runs. Your own
* demands can't use it.
*
* See `MLN_FRAME_DEMAND_TOKEN_STILL_IMAGE` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const FRAME_DEMAND_TOKEN_STILL_IMAGE = 18446744073709551615n;
/**
* The most events that one input reports.
*
* See `MLN_GESTURE_RESULT_EVENT_CAPACITY` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
*/
const GESTURE_RESULT_EVENT_CAPACITY = 4;
/**
* Maximum byte length of a projection name, including its NUL terminator.
*
* See `MLN_PROJECTION_NAME_CAPACITY` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
*/
const PROJECTION_NAME_CAPACITY = 128;
/**
* The most textures that a map's texture ring can have.
*
* See `MLN_TEXTURE_RING_MAX_DEPTH` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const TEXTURE_RING_MAX_DEPTH = 8;
/**
* The null Vulkan non-dispatchable handle.
*
* See `MLN_VULKAN_NON_DISPATCHABLE_HANDLE_NULL` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
*/
const VULKAN_NON_DISPATCHABLE_HANDLE_NULL = 0n;
// src/internal/errors.ts
const names = new Map(Object.entries(Status).map(([name, value]) => [value, name]));
/** The name of a status, or `unknown` for a code this binding does not know. */
function statusName(status) {
	return names.get(status) ?? "unknown";
}
/**
* A failed MapLibre Native call: its status, the status name, the call's own
* diagnostic message, and for a map command, the generation it published.
*/
var MaplibreError = class extends Error {
	constructor(status, diagnostic, generation = 0n) {
		const name = statusName(status);
		super(diagnostic ? `${name}: ${diagnostic}` : name);
		_defineProperty(this, "status", void 0);
		_defineProperty(this, "statusName", void 0);
		_defineProperty(this, "diagnostic", void 0);
		_defineProperty(this, "generation", void 0);
		this.name = "MaplibreError";
		this.status = status;
		this.statusName = name;
		this.diagnostic = diagnostic;
		this.generation = generation;
	}
};
/**
* The loaded addon uses a C library whose C ABI version this package does not
* support. Install the facade and the addon package at the same version.
* The status is {@link Status.unsupported}.
*/
var AbiVersionMismatchError = class extends MaplibreError {
	constructor(diagnostic) {
		super(Status.unsupported, diagnostic);
		this.name = "AbiVersionMismatchError";
	}
};
// src/internal/addon.ts
let native = new Proxy({}, { get() {
	throw new Error("the MapLibre Native browser module is not loaded; call loadModule() first");
} });
let hooks = {};
/** The C ABI version that this binding was generated for. */
const EXPECTED_C_ABI_VERSION = 0;
/**
* Checks the C ABI version of the addon's C library before any other call and
* makes it the addon that every operation calls.
*/
function bindAddon(addon, hostHooks, install) {
	const version = addon.mln_c_version();
	if (version !== EXPECTED_C_ABI_VERSION) throw new AbiVersionMismatchError(`unsupported MapLibre Native C ABI version ${version}; expected ${EXPECTED_C_ABI_VERSION}`);
	install(addon);
	native = addon;
	hooks = hostHooks;
}
// src/internal/realm.ts
const realmRoots = { roots: /* @__PURE__ */ new Map() };
let transaction;
var _entries = /* @__PURE__ */ new WeakMap();
/** The host values that one call registers with native code. */
var Registrations = class {
	constructor() {
		_classPrivateFieldInitSpec(this, _entries, []);
	}
	add(value) {
		const root = {};
		_classPrivateFieldGet2(_entries, this).push([root, value]);
		return root;
	}
	commit(holder = realmRoots) {
		for (const [root, value] of _classPrivateFieldGet2(_entries, this)) {
			holder.roots.set(root, value);
			root.holder = new WeakRef(holder);
		}
		_classPrivateFieldGet2(_entries, this).length = 0;
	}
};
/**
* Runs a call whose arguments register callbacks. The addon registers each
* one through this call's transaction, and the call commits the roots once
* native code accepts them. A call that throws registered nothing.
*/
function withRegistrations(body) {
	const previous = transaction;
	const current = new Registrations();
	transaction = current;
	try {
		return body(current);
	} finally {
		transaction = previous;
	}
}
function register(value) {
	if (transaction === void 0) throw new Error("a callback was converted outside a registering call");
	return transaction.add(value);
}
function retire(root) {
	const holder = root.holder;
	if (holder === void 0) return;
	root.holder = void 0;
	holder.deref()?.roots.delete(root);
}
let adapters = [];
function defineCallbacks(table) {
	adapters = table;
}
let pending = 0;
function hold() {
	if (pending === 0) native.setReferenced(true);
	pending++;
}
function unhold() {
	if (--pending === 0) native.setReferenced(false);
}
/**
* Holds the event loop for one completion, and returns what
* ends the hold, which only its first call does.
*/
function awaitNative() {
	hold();
	let held = true;
	return () => {
		if (held) {
			held = false;
			unhold();
		}
	};
}
/**
* Calls the host value of a registration with the arguments that the addon's
* trampoline converted, or reports the error that converting them threw.
* Returns whether a host value received the arguments: none does once the
* collector reclaims the registration's owner.
*/
function invoke(callback, root, error, ...args) {
	const target = root.holder?.deref()?.roots.get(root);
	if (target === void 0) return false;
	if (error !== void 0) {
		reportError(error);
		return false;
	}
	try {
		adapters[callback](target, args);
	} catch (thrown) {
		reportError(thrown);
	}
	return true;
}
function reportError(error) {
	const report = globalThis.reportError ?? hooks.reportError;
	if (report) report(error);
	else console.error(error);
}
function reportLeak(name, handle) {
	const message = `${name} 0x${handle.toString(16)} was collected while open, so its handle was disposed; release it explicitly`;
	try {
		if (hooks.warnLeak) hooks.warnLeak(message);
		else console.warn(`MapLibre Native: ${message}`);
	} catch (error) {
		reportError(error);
	}
}
function installRealm(addon) {
	addon.install(register, invoke, retire, (status, diagnostic) => new MaplibreError(status, diagnostic), takeNativeRegistration, reportLeak);
}
// src/internal/completions.ts
/**
* Submits an operation and returns its Promise. Throws when native code
* rejects the submission, so a caller can keep its state unchanged.
*/
function submit(start, settle) {
	let resolve;
	let reject;
	const promise = new Promise((fulfil, fail) => {
		resolve = fulfil;
		reject = fail;
	});
	const done = awaitNative();
	const complete = (header, value, error) => {
		done();
		if (error !== void 0) {
			reject(error);
			return;
		}
		try {
			resolve(settle(header, value));
		} catch (thrown) {
			reject(thrown);
		}
	};
	try {
		start(complete);
	} catch (error) {
		done();
		throw error;
	}
	return promise;
}
function check(header) {
	if (header.status !== 0) throw new MaplibreError(header.status, header.diagnostic);
}
/** Like {@link run}, but throws when native code rejects the submission. */
function submitRun(start) {
	return submit(start, (header) => check(header));
}
function rejected(body) {
	try {
		return body();
	} catch (error) {
		return Promise.reject(error);
	}
}
function run(start) {
	return rejected(() => submitRun(start));
}
/**
* A map or runtime command, which resolves once it commits. A failed or
* cancelled command rejects with the generation that it published.
*/
function command(start) {
	return rejected(() => submit(start, (header) => {
		if (header.status !== 0) throw new MaplibreError(header.status, header.diagnostic, header.generation);
		return {
			generation: header.generation,
			renderUpdateGeneration: header.renderUpdateGeneration
		};
	}));
}
/**
* An operation whose value the addon converts through the decoder that its
* export names. A value that fails to convert rejects the Promise.
*/
function query(start) {
	return rejected(() => submit(start, (header, value) => {
		check(header);
		return value;
	}));
}
/**
* An operation that creates its owner at once in a pending state, such as a
* map creation, and reports it ready later.
* `adopt` receives the readiness, which the owner exposes as its `ready`. The
* readiness doesn't keep the owner reachable, so an owner dropped before it is
* ready is still finalized. A rejection that nothing awaits is not reported as
* unhandled, and an `await` of `ready` still sees it.
*/
function attach(start, adopt) {
	let handle = 0n;
	const ready = submitRun((completion) => {
		handle = start(completion);
	});
	ready.catch(() => {});
	return adopt(handle, ready);
}
// \0@oxc-project+runtime@0.160.0/helpers/esm/checkInRHS.js
function _checkInRHS(e) {
	if (Object(e) !== e) throw TypeError("right-hand side of 'in' should be an object, got " + (null !== e ? _typeof(e) : "null"));
	return e;
}
// src/internal/owners.ts
/** The key that only generated code passes to an owner constructor. */
const ADOPT = Symbol("adopt");
/**
* The key that builds an owner of a handle that a callback borrows. The owner
* never releases or disposes the handle.
*/
const BORROW = Symbol("borrow");
function checkKey(key) {
	if (key !== ADOPT && key !== BORROW) throw new TypeError("this object is created by the MapLibre Native API");
}
let stateOf;
var _state = /* @__PURE__ */ new WeakMap();
/** The owner of one native handle. */
var Owner = class {
	constructor(key, handle, name, options = {}) {
		_defineProperty(this, "id", void 0);
		_classPrivateFieldInitSpec(this, _state, void 0);
		checkKey(key);
		this.id = handle;
		if (options.root) armExit();
		const borrowed = key === BORROW;
		_classPrivateFieldSet2(_state, this, {
			handle,
			name,
			parent: options.parent,
			token: borrowed ? void 0 : native.ownerTokenCreate(handle, name, !!options.session),
			released: false,
			borrowed,
			roots: /* @__PURE__ */ new Map()
		});
		options.registrations?.commit(_classPrivateFieldGet2(_state, this));
	}
	/** Whether a release, dispose, or discard has ended the handle. */
	get isClosed() {
		return _classPrivateFieldGet2(_state, this).released;
	}
	/** Names the owner's type, its handle ID, and whether it is closed. */
	toString() {
		const state = _classPrivateFieldGet2(_state, this);
		return `${state.name}(id=0x${state.handle.toString(16)}, closed=${state.released})`;
	}
};
stateOf = (owner) => {
	if (!_state.has(_checkInRHS(owner))) throw new TypeError("not an owner of a MapLibre Native handle");
	return _classPrivateFieldGet2(_state, owner);
};
/**
* The callback roots of an owner, which its registering calls extend. A
* borrowed owner doesn't outlive its callback, so the realm roots the
* registrations made through it until native code releases them.
*/
function rootsOf(owner) {
	const state = stateOf(owner);
	return state.borrowed ? void 0 : state;
}
/** Refuses to release a handle that a callback borrows. */
function checkReleasable(state) {
	if (state.borrowed) throw new MaplibreError(Status.invalidState, `${state.name} is borrowed by a callback, which can't release it`);
}
function released(state) {
	state.released = true;
	state.token = void 0;
}
/**
* Releases the handle through a synchronous call. A second release does
* nothing, and a release that throws leaves the handle with the owner.
*/
function closeSync(owner, release) {
	const state = stateOf(owner);
	checkReleasable(state);
	if (state.released) return;
	release(state.handle, state.token);
	released(state);
}
/**
* Answers the handle through a synchronous call, which ends the handle
* whatever it returns. Unlike a second release, a repeated answer still calls
* native code, which reports the handle stale.
*/
function answerSync(owner, answer) {
	const state = stateOf(owner);
	checkReleasable(state);
	try {
		answer(state.handle, state.token);
	} finally {
		released(state);
	}
}
/**
* Releases the handle through an asynchronous call, whose Promise reports
* retirement. Native code consumes the handle when it accepts the call. A
* release after an accepted one still reaches native code, which reports the
* handle stale.
*/
function closeAsync(owner, release) {
	const state = stateOf(owner);
	let completion;
	try {
		checkReleasable(state);
		completion = release(state.handle, state.token);
	} catch (error) {
		return Promise.reject(error);
	}
	released(state);
	return completion;
}
/**
* Gives a handle that native code transferred to the binding its owner, and
* disposes the handle when the owner cannot be built.
*/
function adopt(handle, construct, dispose) {
	try {
		return construct();
	} catch (error) {
		try {
			dispose(handle);
		} catch {}
		throw error;
	}
}
/**
* Defines the explicit resource management methods on an owner class, when
* the host defines their symbols: `await using` calls `release`, the method
* that waits, and `using` calls `dispose`, the one that doesn't.
*/
function defineDisposers(owner, release, dispose) {
	const symbols = Symbol;
	const define = (symbol, method, value) => {
		if (symbol === void 0 || method === void 0) return;
		Object.defineProperty(owner.prototype, symbol, {
			configurable: true,
			writable: true,
			value
		});
	};
	define(symbols.asyncDispose, release, async function() {
		if (!stateOf(this).released) await this[release]();
	});
	define(symbols.dispose, dispose, function() {
		return this[dispose]();
	});
}
var _active = /* @__PURE__ */ new WeakMap();
var _owner$1 = /* @__PURE__ */ new WeakMap();
var _begin = /* @__PURE__ */ new WeakMap();
var _end = /* @__PURE__ */ new WeakMap();
/**
* The scope of a borrowed view, whose native objects stay valid only while
* {@link ViewScope.use} runs. Native code refuses to release the owner while
* the scope is open.
*/
var ViewScope = class {
	constructor(key, owner, begin, end) {
		_classPrivateFieldInitSpec(this, _active, 0);
		_classPrivateFieldInitSpec(this, _owner$1, void 0);
		_classPrivateFieldInitSpec(this, _begin, void 0);
		_classPrivateFieldInitSpec(this, _end, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_owner$1, this, owner);
		_classPrivateFieldSet2(_begin, this, begin);
		_classPrivateFieldSet2(_end, this, end);
	}
	/** Runs `body` synchronously inside a native view scope. */
	use(body) {
		var _this$active;
		const scope = _classPrivateFieldGet2(_begin, this).call(this, _classPrivateFieldGet2(_owner$1, this).id);
		_classPrivateFieldSet2(_active, this, (_this$active = _classPrivateFieldGet2(_active, this), _this$active++, _this$active));
		try {
			const result = body(this);
			if (typeof result?.then === "function") throw new TypeError("a view callback must complete synchronously");
			return result;
		} finally {
			var _this$active3;
			_classPrivateFieldSet2(_active, this, (_this$active3 = _classPrivateFieldGet2(_active, this), _this$active3--, _this$active3));
			_classPrivateFieldGet2(_end, this).call(this, scope);
		}
	}
	/** Returns `value` inside an active scope, and throws outside one. */
	active(value) {
		if (_classPrivateFieldGet2(_active, this) === 0) throw new MaplibreError(Status.invalidState, "a borrowed native value is readable only while its view callback runs");
		return value;
	}
};
let exitArmed = false;
/**
* Ends native work before exit() on the first root owner: a synchronous exit
* listener closes every realm's wake shim and abandons every render session.
*/
function armExit() {
	if (exitArmed) return;
	exitArmed = true;
	hooks.onExit?.(() => native.shutdownAtExit());
}
// src/generated_operations.ts
/**
* Returns the API epoch of the library.
*
* Headers and a library with different epochs aren't compatible.
*
* See `mln_c_version` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
function cVersion() {
	return native.mln_c_version();
}
/**
* Reports every setting of a recognizer created with `options`, without a map:
* the settings that `options` sets, and the defaults for the rest. `options`
* may be null for every default.
*
* See `mln_gesture_resolve_options` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
*
* Errors:
*
* - `Status.invalidArgument` when an option is out of range.
*/
function gestureResolveOptions(options) {
	return native.mln_gesture_resolve_options(options);
}
/**
* Reads what this build of the library renders with.
*
* See `mln_library_get_capabilities` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
function getLibraryCapabilities() {
	return native.mln_library_get_capabilities();
}
/**
* Reads whether the library may use the network, and how it decides.
*
* See `mln_network_get_state` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
function getNetworkState() {
	return native.mln_network_get_state();
}
/**
* Gives the library the Java VM and the app context that it needs on Android.
*
* Call it before creating a runtime. `jniEnv` is the calling thread's
* `JNIEnv*`, and `context` is an Android `Context`, such as the application.
* When the app holds `android.permission.ACCESS_NETWORK_STATE`, the context
* also enables automatic network reachability monitoring and, where the
* platform provides it, HTTP through `android.net.http.HttpEngine`. Without
* that permission, HTTP goes through `HttpURLConnection`, which needs only
* `android.permission.INTERNET`.
*
* See `mln_android_init` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/android_8h.html).
*/
function initAndroid(jniEnv, context) {
	native.mln_android_init(jniEnv, context);
}
/**
* Selects the severities that the library logs on a background thread.
*
* The library logs other severities on the thread that logged them. `mask`
* applies to every runtime in the process.
*
* See `mln_log_set_async_severity_mask` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/logging_8h.html).
*/
function setLogAsyncSeverityMask(mask) {
	native.mln_log_set_async_severity_mask(mask);
}
/**
* Sends the log messages of every runtime in the process to a callback.
*
* The callback replaces the one set before. A null `handler` removes the
* callback, and log messages go to the platform's log again.
*
* Each message goes to the callback that was set when the library logged it,
* and to the platform's log as that callback's `platform_severities` say. A
* replaced callback can still run after this returns, for messages logged
* before.
*
* The callback runs asynchronously on the JavaScript thread that registered it,
* after native queues the call.
*
* See `mln_log_set_callback` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/logging_8h.html).
*/
function setLogCallback(handler) {
	return withRegistrations((registrations) => {
		native.mln_log_set_callback(handler);
		registrations.commit();
	});
}
/**
* Sets how the library decides whether it may use the network.
*
* The mode starts as `NetworkMode.automatic` and applies to every runtime in
* the process. While the effective status is `NetworkStatus.offline`, the
* library starts no network requests. Waiting requests retry when the status
* returns to `NetworkStatus.online` or the active network path changes.
*
* See `mln_network_set_mode` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
*/
function setNetworkMode(mode) {
	native.mln_network_set_mode(mode);
}
/**
* Allocates `size` bytes of linear memory aligned to `align`, a power of two.
*
* Returns null when `size` is 0, `align` isn't a power of two, or allocation
* fails. Growing memory detaches existing `ArrayBuffer` views; recreate views
* after each call.
*
* See `mln_web_alloc` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/web_8h.html).
*/
function webAlloc(size, align) {
	return native.mln_web_alloc(size, align);
}
/**
* Frees memory allocated by `webAlloc()` with the same `size` and `align`.
*
* Freeing null does nothing.
*
* See `mln_web_free` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/web_8h.html).
*/
function webFree(pointer, size, align) {
	native.mln_web_free(pointer, size, align);
}
/**
* Releases a handle created with `mlnWebObjectInsert()`.
*
* Releasing `0` or an unknown handle does nothing.
*
* See `mln_web_object_release` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/web_8h.html).
*/
function webObjectRelease(object) {
	native.mln_web_object_release(object);
}
/**
* A rendered frame that the caller holds to read or show.
*
* Give it back with `AcquiredFrameHandle.release()` once your GPU's reads are
* done. Disposing of it instead gives it up without saying when your GPU stops
* reading it, so the map never renders into its texture again, even when
* `MapHandle.setTarget()` gives it the texture again, until
* `MapHandle.releaseTarget()` releases the ring. A view that is open on the
* frame keeps the frame's sync objects in place until it ends.
*
* See `mln_acquired_frame` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var AcquiredFrameHandle = class extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, parent, registrations) {
		super(key, handle, "AcquiredFrameHandle", {
			parent,
			registrations
		});
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	discard() {
		closeSync(this, (handle, token) => native.mln_acquired_frame_discard(handle, token));
	}
	/**
	* Reads the size, scale factor, and ring slot of an acquired frame's texture.
	*
	* It succeeds until you release or dispose of the frame, whatever the
	* session's state.
	*
	* See `mln_acquired_frame_get_info` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/texture_8h.html).
	*/
	getInfo() {
		return native.mln_acquired_frame_get_info(this.id);
	}
	/**
	* Reads the frame result of an acquired frame.
	*
	* It succeeds until you release or dispose of the frame, whatever the map's
	* render state.
	*
	* See `mln_acquired_frame_get_result` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*/
	getResult() {
		return native.mln_acquired_frame_get_result(this.id);
	}
	/**
	* Gives an acquired frame back to the map once you're done reading it.
	*
	* `consumerCompletion` says when your GPU work on the texture, and on its
	* depth texture, finishes. Pass `GpuSyncKind.cpuComplete` when that work has
	* already finished. The map waits for that point before it renders into the
	* textures again. If that wait fails, such as for an OpenGL fence outside the
	* target's share group, rendering fails.
	*
	* See `mln_acquired_frame_release` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when `RenderCapabilities.consumerSyncKinds` lacks
	*   the kind of `consumerCompletion`.
	*/
	release(consumerCompletion) {
		closeSync(this, (handle, token) => native.mln_acquired_frame_release(handle, token, consumerCompletion));
	}
	/**
	* Reads what to wait for before you read an acquired frame's texture.
	*
	* See `mln_acquired_frame_get_producer_sync` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.targetLost` when rendering failed, or you detached, abandoned, or
	*   disposed the target or map.
	*/
	withProducerSync(use) {
		return new ViewScope(ADOPT, this, (handle) => native.mln_acquired_frame_view_begin(handle), (scope) => native.mln_acquired_frame_view_end(scope)).use((scope) => use(new ScopedGpuSync(ADOPT, scope, native.mln_acquired_frame_get_producer_sync(this.id))));
	}
	/**
	* Gets a texture of an acquired frame, of the kind `kind`.
	*
	* Wait for `AcquiredFrameHandle.withProducerSync()` before you use the
	* texture. Once you release the frame with `AcquiredFrameHandle.release()`,
	* the session may render into the texture again.
	*
	* See `mln_acquired_frame_get_texture` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/texture_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when the frame has no texture of `kind`.
	* - `Status.targetLost` when the session failed, or you detached, abandoned,
	*   or disposed it.
	*/
	withTexture(kind, use) {
		return new ViewScope(ADOPT, this, (handle) => native.mln_acquired_frame_view_begin(handle), (scope) => native.mln_acquired_frame_view_end(scope)).use((scope) => use(scopeAcquiredFrameTexture(scope, native.mln_acquired_frame_get_texture(this.id, kind))));
	}
};
defineDisposers(AcquiredFrameHandle, void 0, void 0);
/**
* A gesture recognizer that moves a map's camera.
*
* A glide that it started keeps going after you dispose of it.
*
* See `mln_gesture_recognizer` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var GestureRecognizerHandle = class extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "GestureRecognizerHandle", { registrations });
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_gesture_recognizer_dispose(handle, token));
	}
	/**
	* Handles one input at `timeMs`, in milliseconds on any clock that only goes
	* forward, the same for every input and frame.
	*
	* See `mln_gesture_recognizer_handle` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `input` isn't a valid input.
	*/
	handle(input, timeMs) {
		return native.mln_gesture_recognizer_handle(this.id, input, timeMs);
	}
	/**
	* Changes the settings whose bits are set, from the next input on.
	*
	* See `mln_gesture_recognizer_set_options` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when an option is out of range.
	*/
	setOptions(options) {
		native.mln_gesture_recognizer_set_options(this.id, options);
	}
};
defineDisposers(GestureRecognizerHandle, void 0, "dispose");
/**
* A GPU, and the queue that maps attached to it share.
*
* Render sessions on the device keep using it after you dispose of it, until
* they detach or their release finishes.
*
* When the GPU loses a Vulkan device or removes a D3D12 device, or Metal
* rejects work on a device, as iOS does for work sent while the app is in the
* background, the sessions on it fail with `Status.targetLost`, and it renders
* nothing again: dispose of it, and attach the maps on a new one.
*
* See `mln_gpu_device` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var GpuDeviceHandle = class GpuDeviceHandle extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "GpuDeviceHandle", { registrations });
	}
	/**
	* Creates a GPU device that the library owns, for maps to share.
	*
	* Maps attached on a device share its GPU and queue: one `VkDevice` and
	* queue, one `MTLDevice` and command queue, or one OpenGL share group.
	* `MapHandle.attachTarget()` creates a device of its own when it gets none.
	* Create one to share it among many maps, or to pick the backend or the GPU.
	* A Vulkan device enables the presentation, timeline semaphore, external
	* memory, and external semaphore extensions that its GPU offers.
	*
	* See `mln_gpu_device_create` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gpu__device_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when this build or platform lacks `backend`, when
	*   the device can't render with `open_gl_client_api`, when options name a
	*   GPU that the backend can't select (an OpenGL device takes no
	*   `adapter_index`, `adapter_uuid`, or `adapter_luid`, only a Vulkan device
	*   takes `adapter_uuid`, and only a Vulkan or D3D12 device `adapter_luid`),
	*   when a device that doesn't render with Vulkan gets a `queue_lock`, or in
	*   a browser for every backend: WebGPU makes devices asynchronously, and a
	*   WebGL2 context needs a canvas. Attach without a device, which the session
	*   makes itself, or wrap your WebGL2 context.
	* - `Status.notFound` when no GPU matches `adapter_index`, `adapter_uuid`, or
	*   `adapter_luid`.
	* - `Status.nativeError` when the platform can't create the device.
	*/
	static create(options) {
		return withRegistrations((registrations) => {
			const handle = native.mln_gpu_device_create(options);
			return adopt(handle, () => new GpuDeviceHandle(ADOPT, handle, registrations), (disposed) => native.mln_gpu_device_dispose(disposed, void 0));
		});
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_gpu_device_dispose(handle, token));
	}
	/**
	* Reads what the device can do.
	*
	* Check `export_kinds` before you attach an exported ring, to choose between
	* the ring and a way of your own to show the map.
	*
	* See `mln_gpu_device_get_capabilities` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gpu__device_8h.html).
	*/
	getCapabilities() {
		return native.mln_gpu_device_get_capabilities(this.id);
	}
	/**
	* Gets the native objects of a Vulkan or D3D12 device.
	*
	* Use them to make the textures of a borrowed ring, or a surface, that
	* sessions on the device render to.
	*
	* See `mln_gpu_device_get_native_context` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gpu__device_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when the device renders with neither Vulkan nor
	*   D3D12.
	*/
	getNativeContext() {
		return native.mln_gpu_device_get_native_context(this.id);
	}
	/**
	* Wraps your GPU device or graphics context, so that sessions render on it.
	*
	* For Vulkan, sessions render into your images, present to your surfaces, and
	* submit to your queue, under your queue lock when you give one; sessions of
	* several devices that wrap one queue never submit to it at once. For Metal
	* and D3D12, sessions render into your textures and submit to your queue. For
	* WGL and EGL, each session makes a context of its own that shares objects
	* with yours, so that it can render into your textures and present to your
	* surfaces. WebGL has no share groups: its sessions render in your context
	* into a borrowed ring of your `WebGLTexture`s, or present to a web canvas
	* target whose canvas is the context's own, and take turns in the context;
	* the library resets the context's state that it tracks at the start of each
	* frame, and leaves it undefined after.
	*
	* See `mln_gpu_device_wrap` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gpu__device_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when this build or platform lacks the descriptor's
	*   backend or OpenGL context provider, when a D3D12 device runs no shader
	*   model 6.0, when its `command_queue` isn't a direct queue of `device`, or
	*   when the library can't load DXC (`dxcompiler.dll`) to compile D3D12
	*   shaders.
	* - `Status.invalidArgument` when a D3D12 `device` or `command_queue` isn't
	*   of its interface, or when a Vulkan `enabled_features` isn't a
	*   `VkPhysicalDeviceFeatures2` or reports a feature that the GPU lacks.
	* - `Status.nativeError` when the library can't load a Vulkan device's
	*   functions or when the platform rejects an OpenGL context.
	*/
	static wrap(descriptor) {
		return withRegistrations((registrations) => {
			const handle = native.mln_gpu_device_wrap(descriptor);
			return adopt(handle, () => new GpuDeviceHandle(ADOPT, handle, registrations), (disposed) => native.mln_gpu_device_dispose(disposed, void 0));
		});
	}
};
defineDisposers(GpuDeviceHandle, void 0, "dispose");
/**
* A map, with its style and camera.
*
* See `mln_map` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var MapHandle = class extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, parent, ready, registrations) {
		super(key, handle, "MapHandle", {
			parent,
			registrations,
			session: true
		});
		_defineProperty(this, "ready", void 0);
		this.ready = ready ?? Promise.resolve();
	}
	/** The commands of this owner that discard their outcomes. */
	get discarding() {
		return new MapHandleDiscarding(ADOPT, this);
	}
	/**
	* Stops rendering right away, without running pending graphics work.
	*
	* Use it when the target's graphics objects are going away and a detach can't
	* finish first. Pending work completes with `Status.targetLost`, and pending
	* frame demands finish with `RenderResult.targetNotReady`. Once the call
	* returns, the library no longer uses your graphics objects, and you can
	* attach another target to the map.
	*
	* Abandon keeps OpenGL and WebGPU objects until the process exits, and
	* reports how many it kept. Detach the target instead to free them. With
	* `keepGraphics`, abandon makes no graphics call and keeps every graphics
	* object until the process exits, so you can call it after the graphics
	* objects behind the target are gone, such as during your runtime's shutdown.
	*
	* A call from another thread waits for a render call that a library thread is
	* running for the map. A target driven by
	* `RenderDriverKind.callerGraphicsThread` that you abandon from another
	* thread keeps its graphics objects, as with `keepGraphics`, because only its
	* graphics thread may free them.
	*
	* See `mln_map_abandon_target` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*/
	abandonTarget(keepGraphics) {
		return native.mln_map_abandon_target(this.id, keepGraphics);
	}
	/**
	* Takes the newest rendered frame from the map's texture ring, if one is
	* ready.
	*
	* Older frames that you haven't acquired are dropped, and the map can render
	* over a frame before you acquire it. While you hold a frame in every texture
	* of the ring, new frames wait until you release one. When no frame is ready,
	* it succeeds and writes the null handle.
	*
	* See `mln_map_acquire_frame` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when the map's render capabilities lack
	*   `RenderCapabilityFlag.frameAcquisition`.
	* - `Status.targetLost` or `Status.nativeError`, as
	*   `RenderSnapshot.failureStatus` reports, when rendering has failed.
	* - `Status.invalidState` when the map has no attached target, or you
	*   detached or abandoned it.
	*/
	acquireFrame() {
		const handle = native.mln_map_acquire_frame(this.id);
		return handle === void 0 ? void 0 : adopt(handle, () => new AcquiredFrameHandle(ADOPT, handle, this), (disposed) => native.mln_acquired_frame_discard(disposed, void 0));
	}
	/**
	* Adds a layer to the map's style.
	*
	* `layerJson` is a
	* &#91;layer&#93;(https://maplibre.org/maplibre-style-spec/layers/) object.
	* The layer goes below the layer named `beforeLayerId`, or above every layer
	* when `beforeLayerId` is empty.
	*
	* See `mln_map_add_style_layer_json` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no layer named `beforeLayerId`, or
	*   no source with the ID that the layer uses.
	* - `Status.alreadyExists` when the style already has a layer with the new
	*   layer's ID.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	addStyleLayerJson(layerJson, beforeLayerId) {
		return command((completion) => native.mln_map_add_style_layer_json(this.id, layerJson, beforeLayerId, completion));
	}
	/**
	* Adds a source to the map's style.
	*
	* `sourceJson` is a
	* &#91;source&#93;(https://maplibre.org/maplibre-style-spec/sources/) object.
	* An image source without a `url` shows nothing until
	* `MapHandle.updateImageSource()` gives it an image or a URL, and a GeoJSON
	* source without `data` shows nothing until
	* `MapHandle.setGeoJsonSourceData()` gives it data.
	*
	* See `mln_map_add_style_source_json` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.alreadyExists` when the style already has a source named
	*   `sourceId`.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	addStyleSourceJson(sourceId, sourceJson) {
		return command((completion) => native.mln_map_add_style_source_json(this.id, sourceId, sourceJson, completion));
	}
	/**
	* Moves the camera relative to where it is.
	*
	* `delta` can pan the map's content by an offset on the screen, scale the
	* zoom, and add to the bearing and pitch. An anchor keeps one screen point in
	* place while the scale, bearing, or pitch changes. An anchor needs one of
	* those changes, and combines with an offset only when the delta has no
	* animation. The function finishes when the map applies the delta, before an
	* animation ends.
	*
	* A delta that replaces an animated one starts from where that animation left
	* the camera, so the rest of the replaced change never happens. To reach an
	* exact camera, use `MapHandle.updateCamera()`.
	*
	* See `mln_map_apply_camera_delta` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	applyCameraDelta(delta) {
		return withRegistrations((registrations) => command((completion) => {
			native.mln_map_apply_camera_delta(this.id, delta, completion);
			registrations.commit(rootsOf(this));
		}));
	}
	/**
	* Attaches a render target to `map` so that the map renders into `target`.
	*
	* The map renders on `device`. When `device` is null, the map creates a
	* device with the default options, and releases it when the target detaches
	* or the map is released.
	*
	* If attaching fails, the map stays in `RenderState.failed` so
	* `MapHandle.getRenderFailure()` can read the error; call
	* `MapHandle.detachTarget()` or `MapHandle.abandonTarget()` before attaching
	* another target.
	*
	* See `mln_map_attach_target` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when a borrowed ring has depth textures, but not
	*   one for each of its textures.
	* - `Status.invalidState` when the map already has an attached target, or a
	*   window is minimized or has no client area.
	* - `Status.unsupported` when the device's
	*   `GpuDeviceCapabilities.targetKinds` lacks the target's kind, or, for a
	*   null `device`, when no backend of this build renders to it, when
	*   `options` sets `keep_depth` for a target other than an exported ring, or
	*   when a borrowed ring's depth format isn't one of the device's
	*   `GpuDeviceCapabilities.depthStencilFormats`.
	* - `Status.invalidState` when a window was minimized or had no client area
	*   when the attach ran.
	* - `Status.unsupported` when the GPU or the graphics driver can't present to
	*   the window.
	* - `Status.nativeError` when `device` is null and the platform can't create
	*   a device, or when the library can't create its graphics context or
	*   present to the window.
	*/
	attachTarget(target, device, options) {
		return withRegistrations((registrations) => run((completion) => {
			native.mln_map_attach_target(this.id, target, device?.id, options, completion);
			registrations.commit(rootsOf(this));
		}));
	}
	/**
	* Holds back the map's changes from rendering until
	* `MapHandle.endCommandGroup()`, so they show in the same frame.
	*
	* Groups nest, and the changes render when the outermost group ends.
	*
	* See `mln_map_begin_command_group` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	beginCommandGroup() {
		return command((completion) => native.mln_map_begin_command_group(this.id, completion));
	}
	/**
	* Computes a camera that fits `area` in the map's view.
	*
	* The camera sets the center, zoom, focus, bearing, and pitch, so moving to
	* it shows the view that it fits. Its zoom is the highest that keeps the area
	* in the frame that `fitOptions` describes and on the ground the view draws,
	* under the flat map's horizon and on the side of the globe the camera sees,
	* no higher than their `max_zoom`, and within the map's zoom limits. An area
	* that needs a lower zoom than the limits allow gets the lowest, as does one
	* that no zoom shows whole on the globe, or that reaches past a focal point
	* on the frame's edge. Of bounds on the globe, the zoom keeps the corners and
	* the middles of the edges inside the frame, and the edges bulge past it a
	* little between them.
	*
	* See `mln_map_camera_for_area` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when the map's padding and the margin leave the
	*   frame empty or the focal point outside it.
	*/
	cameraForArea(area, fitOptions) {
		return query((completion) => native.mln_map_camera_for_area(this.id, area, fitOptions, completion));
	}
	/**
	* Stops running camera animations where they are.
	*
	* With a null `transitionId`, it stops every animation. Otherwise it stops
	* the animations whose animation options set that transition ID, and the
	* others keep running. The end handler of each stopped animation reports
	* `CameraTransitionOutcome.cancelled`.
	*
	* See `mln_map_cancel_camera_transitions` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	cancelCameraTransitions(transitionId) {
		return command((completion) => native.mln_map_cancel_camera_transitions(this.id, transitionId, completion));
	}
	/**
	* Clears the data that the map's renderer holds, such as loaded tiles, and
	* draws the map again.
	*
	* See `mln_map_clear_data` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.targetLost` when the map loses its target before the work runs.
	*/
	clearData() {
		return run((completion) => native.mln_map_clear_data(this.id, completion));
	}
	/**
	* Asks the map to render a frame.
	*
	* The frame shows the map commands that you sent before the call, and the
	* map's camera animations as they are at the time of the call. Demand each
	* frame when the display is ready for it, so that animations move evenly.
	* `MapHandle.setFramePacing()` does that for you.
	*
	* You can call it once `MapHandle.attachTarget()` returns. While the attach
	* runs, the demand waits for it to complete. Every demand finishes with one
	* frame result that carries its token, and `MapHandle.drainFrameResults()`
	* takes it. A demand without `FrameDemandFlag.force` replaces each pending
	* demand with the same flags.
	*
	* See `mln_map_demand_frame` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `demand.token` is
	*   `FRAME_DEMAND_TOKEN_STILL_IMAGE` or `FRAME_DEMAND_TOKEN_PACED`.
	* - `Status.targetLost` or `Status.nativeError`, as
	*   `RenderSnapshot.failureStatus` reports, when rendering has failed.
	* - `Status.invalidState` when the map has no attached target, or you
	*   detached or abandoned it, or disposed of a frame from every texture of
	*   its ring.
	*/
	demandFrame(demand) {
		native.mln_map_demand_frame(this.id, demand);
	}
	/**
	* Detaches the map's render target and frees its graphics objects.
	*
	* Release every acquired frame first. Pending frame demands finish with
	* `RenderResult.targetNotReady`. Once the detach completes, the library no
	* longer uses your graphics objects, and you can attach another target to the
	* map.
	*
	* See `mln_map_detach_target` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.targetLost` when the map loses its target before the detach runs.
	*/
	detachTarget() {
		return run((completion) => native.mln_map_detach_target(this.id, completion));
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_map_dispose(handle, token));
	}
	/**
	* Takes the frame results that the map has queued.
	*
	* When no result is queued, it succeeds and writes the null handle and an
	* empty view.
	*
	* See `mln_map_drain_frame_results` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*/
	drainFrameResults() {
		return native.mln_map_drain_frame_results(this.id) ?? [];
	}
	/**
	* Ends the group that `MapHandle.beginCommandGroup()` began.
	*
	* See `mln_map_end_command_group` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	endCommandGroup() {
		return command((completion) => native.mln_map_end_command_group(this.id, completion));
	}
	/**
	* Moves the camera to fit `area` in the map's view, at once or with an
	* animation.
	*
	* The camera is the one that `MapHandle.cameraForArea()` computes after the
	* commands sent before this one apply. The function finishes when the map
	* applies the change, before an animation ends.
	*
	* See `mln_map_fit_camera` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `MapHandle.cameraForArea()` would. The
	*   camera doesn't move.
	*/
	fitCamera(area, update) {
		return withRegistrations((registrations) => command((completion) => {
			native.mln_map_fit_camera(this.id, area, update, completion);
			registrations.commit(rootsOf(this));
		}));
	}
	/**
	* Creates a gesture recognizer that moves `map`'s camera.
	*
	* Its moves go to the map as camera commands, which apply asynchronously, and
	* the map's snapshot and camera events report them as gestures. After the map
	* is released, its moves do nothing. `options` may be null for every default.
	*
	* See `mln_gesture_recognizer_create` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/gesture_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when an option is out of range.
	*/
	gestureRecognizerCreate(options) {
		const handle = native.mln_gesture_recognizer_create(this.id, options);
		return adopt(handle, () => new GestureRecognizerHandle(ADOPT, handle), (disposed) => native.mln_gesture_recognizer_dispose(disposed, void 0));
	}
	/**
	* Computes the camera `bearing` (degrees clockwise in (-180, 180&#93;) that
	* aligns geographic `headingDegrees` (degrees clockwise from true North) with
	* the map's up axis at `coordinate` (or the view's camera center when
	* `coordinate` is null) in `view`, or in the map's current view when `view`
	* is null.
	*
	* Pass `0.0` to align true North with map-up (for example, when resetting a
	* compass), or a course heading for heading-up navigation. Reports
	* `has_bearing = false` on non-geographic projections, at either pole, or
	* outside the projection's domain.
	*
	* See `mln_map_get_bearing_for_heading` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/view_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` until `RuntimeHandle.createMap()` completes with
	*   `Status.ok`.
	* - `Status.invalidArgument` when `view`, `coordinate`, or `headingDegrees`
	*   is invalid.
	*/
	getBearingForHeading(view, coordinate, headingDegrees) {
		return native.mln_map_get_bearing_for_heading(this.id, view, coordinate, headingDegrees);
	}
	/**
	* Reads the map's camera.
	*
	* The query reads the camera after the map applies the commands sent before
	* it.
	*
	* See `mln_map_get_camera` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	getCamera() {
		return query((completion) => native.mln_map_get_camera(this.id, completion));
	}
	/**
	* Reads the zoom level at which a cluster of a clustered GeoJSON source
	* splits.
	*
	* `clusterId` is the "cluster_id" property of a cluster feature. At the
	* result's zoom level, the cluster splits into two or more clusters or
	* points.
	*
	* A cluster ID can go out of date as `MapHandle.getClusterFeatures()`
	* describes.
	*
	* See `mln_map_get_cluster_expansion_zoom` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/query_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the map's most recent render attempt had no source
	*   named `sourceId`, or the source has no cluster `clusterId`.
	* - `Status.invalidArgument` when the source isn't a GeoJSON source with
	*   clustering turned on.
	*/
	getClusterExpansionZoom(sourceId, clusterId) {
		return query((completion) => native.mln_map_get_cluster_expansion_zoom(this.id, sourceId, clusterId, completion));
	}
	/**
	* Reads features of a cluster in a clustered GeoJSON source, as a GeoJSON
	* feature collection.
	*
	* `clusterId` is the "cluster_id" property of a cluster feature. `selection`
	* picks the cluster's children or a page of its points.
	*
	* The query reads the source's data from the map's most recent render
	* attempt, so a change to the data shows once the map tries to render again.
	*
	* A cluster ID belongs to one version of the source's data. After the data
	* changes, feature queries can return IDs from the earlier version until the
	* source's tiles reload, and such an ID completes with `Status.notFound` or
	* names a different cluster. Query the features again for current IDs.
	*
	* See `mln_map_get_cluster_features` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/query_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the map's most recent render attempt had no source
	*   named `sourceId`, or the source has no cluster `clusterId`.
	* - `Status.invalidArgument` when the source isn't a GeoJSON source with
	*   clustering turned on.
	*/
	getClusterFeatures(sourceId, clusterId, selection) {
		return query((completion) => native.mln_map_get_cluster_features(this.id, sourceId, clusterId, selection, completion));
	}
	/**
	* Reads the state of a feature, as a JSON object.
	*
	* The object is empty when the feature has no state, including after its
	* source leaves the style or a style loads, as `MapHandle.setFeatureState()`
	* describes.
	*
	* See `mln_map_get_feature_state` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	getFeatureState(selector) {
		return query((completion) => native.mln_map_get_feature_state(this.id, selector, completion));
	}
	/**
	* Reads the global state of the map's style as a JSON object.
	*
	* See `mln_map_get_global_state` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	getGlobalState() {
		return query((completion) => native.mln_map_get_global_state(this.id, completion));
	}
	/**
	* Reads the JSON of the style that the map loaded.
	*
	* The JSON doesn't include the changes made to the style since it loaded.
	*
	* See `mln_map_get_loaded_style_json` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	getLoadedStyleJson() {
		return query((completion) => native.mln_map_get_loaded_style_json(this.id, completion));
	}
	/**
	* Reads properties of `coordinate` (or the view's camera center when
	* `coordinate` is null) in `view`, or in the map's current view when `view`
	* is null.
	*
	* Computes only the properties requested in `fields` (`0` reads only
	* `is_geographic`). Over terrain, elevation reads the ground that the map
	* drew when the view shares its coordinate system.
	*
	* See `mln_map_get_location_info` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/view_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` until `RuntimeHandle.createMap()` completes with
	*   `Status.ok`.
	* - `Status.invalidArgument` if `view` or `coordinate` is invalid, or if
	*   `fields` sets unknown bits.
	*/
	getLocationInfo(view, coordinate, fields) {
		return native.mln_map_get_location_info(this.id, view, coordinate, fields);
	}
	/**
	* Reads what the map's attached render target supports.
	*
	* See `mln_map_get_render_capabilities` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` when no render target has been attached to the map.
	*/
	getRenderCapabilities() {
		return native.mln_map_get_render_capabilities(this.id);
	}
	/**
	* Reads the message of the error that made rendering fail.
	*
	* `RenderSnapshot.failureStatus` reports the error's status. The message is
	* empty while rendering hasn't failed, and doesn't change once it fails until
	* a new target is attached.
	*
	* See `mln_map_get_render_failure` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*/
	getRenderFailure() {
		return native.mln_map_get_render_failure(this.id);
	}
	/**
	* Reads the current state of the map's rendering.
	*
	* See `mln_map_get_render_snapshot` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*/
	getRenderSnapshot() {
		return native.mln_map_get_render_snapshot(this.id);
	}
	/**
	* Copies the map's state.
	*
	* The copy doesn't wait for pending commands. To read the camera after they
	* apply, use `MapHandle.getCamera()`.
	*
	* See `mln_map_get_snapshot` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` until `RuntimeHandle.createMap()` completes with
	*   `Status.ok`.
	*/
	getSnapshot() {
		return native.mln_map_get_snapshot(this.id);
	}
	/**
	* Reads an image of the map's style.
	*
	* Completes with no value when the style has no image named `imageId`.
	*
	* See `mln_map_get_style_image` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	getStyleImage(imageId) {
		return query((completion) => native.mln_map_get_style_image(this.id, imageId, completion));
	}
	/**
	* Reads a layer of the map's style as a
	* &#91;layer&#93;(https://maplibre.org/maplibre-style-spec/layers/) object.
	*
	* Completes with no value when the style has no layer named `layerId`.
	*
	* See `mln_map_get_style_layer_json` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	getStyleLayerJson(layerId) {
		return query((completion) => native.mln_map_get_style_layer_json(this.id, layerId, completion));
	}
	/**
	* Reads a property of a layer in the map's style.
	*
	* The value can differ in form from the value that was set: a color set as
	* `"#ff0000"` reads back as `"rgba(255,0,0,1)"`.
	*
	* Completes with no value when the layer doesn't set the property.
	*
	* See `mln_map_get_style_layer_property` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no layer named `layerId`.
	*/
	getStyleLayerProperty(layerId, propertyName) {
		return query((completion) => native.mln_map_get_style_layer_property(this.id, layerId, propertyName, completion));
	}
	/**
	* Reads a &#91;root
	* property&#93;(https://maplibre.org/maplibre-style-spec/root/) of the map's
	* style.
	*
	* The value can differ in form from the value that was set: a color set as
	* `"#ff0000"` reads back as `"rgba(255,0,0,1)"`.
	*
	* Completes with no value when neither the style nor the library sets the
	* property. The library can give a property a value of its own, such as a
	* default `transition`.
	*
	* See `mln_map_get_style_root_property` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `propertyName` isn't a root property, or is
	*   `sources` or `layers`.
	*/
	getStyleRootProperty(propertyName) {
		return query((completion) => native.mln_map_get_style_root_property(this.id, propertyName, completion));
	}
	/**
	* Reads a source of the map's style as a
	* &#91;source&#93;(https://maplibre.org/maplibre-style-spec/sources/) object.
	*
	* Adding the object back with `MapHandle.addStyleSourceJson()` adds the same
	* source, except for its data when it has no URL: a GeoJSON source's object
	* has `data` only when the source loads its GeoJSON from a URL, and none when
	* its JSON or `MapHandle.setGeoJsonSourceData()` gave the GeoJSON. An image
	* source's object has no `url` once `MapHandle.updateImageSource()` gives it
	* an image.
	*
	* The object holds the settings that `MapHandle.setStyleSourceOptions()`
	* changed. A tile source's `attribution` is its TileJSON's once that loads,
	* which raises `RuntimeEventType.mapSourceChanged`, unless the source's JSON
	* gives one.
	*
	* Completes with no value when the style has no source named `sourceId`.
	*
	* See `mln_map_get_style_source_json` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	getStyleSourceJson(sourceId) {
		return query((completion) => native.mln_map_get_style_source_json(this.id, sourceId, completion));
	}
	/**
	* Reads the URL of the map's style.
	*
	* The URL is empty when the style came from JSON text.
	*
	* See `mln_map_get_style_url` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	getStyleUrl() {
		return query((completion) => native.mln_map_get_style_url(this.id, completion));
	}
	/**
	* Invalidates host-dependent expression functions on `map` so affected style
	* properties, color ramps, and tiled layouts re-evaluate on the next frame.
	*
	* Pass `function_count == 0` (`functionNames` may be null) to invalidate all
	* host-dependent expression functions on `map`. Otherwise, only properties,
	* color ramps, and tiled sources referencing at least one named function are
	* invalidated.
	*
	* See `mln_map_invalidate_expression_functions` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	invalidateExpressionFunctions(functionNames) {
		return command((completion) => native.mln_map_invalidate_expression_functions(this.id, functionNames, completion));
	}
	/**
	* Makes a plugin source load tiles anew.
	*
	* `SourceTileSelection & { kind: "all" }` clears every live and cached tile
	* of the source, so they load anew. A tile or region makes the source ask
	* again for the tiles it selects that the map still needs.
	*
	* See `mln_map_invalidate_source_tiles` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/plugin__source_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no source named `sourceId`.
	* - `Status.invalidArgument` when the tile is out of range, the region is
	*   invalid, or the source named `sourceId` is not a plugin source.
	*/
	invalidateSourceTiles(sourceId, tiles) {
		return command((completion) => native.mln_map_invalidate_source_tiles(this.id, sourceId, tiles, completion));
	}
	/**
	* Computes the area that the map would show with `camera`.
	*
	* Camera fields that `camera` doesn't set come from the map's camera. The
	* longitudes can fall outside -180 to 180, so a view across the antimeridian
	* gives one continuous range.
	*
	* See `mln_map_lat_lng_bounds_for_camera` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	latLngBoundsForCamera(camera) {
		return query((completion) => native.mln_map_lat_lng_bounds_for_camera(this.id, camera, completion));
	}
	/**
	* Finds the coordinates at screen points in `view`, or in the map's current
	* view when `view` is null.
	*
	* When `view` is null, converts in the map's view as of its latest snapshot
	* (`MapHandle.getSnapshot()`). Otherwise converts in `view` (such as a frame
	* result's or snapshot's), resolving any projection named in
	* `view->projection` against `map`'s registry. Over terrain, points convert
	* on the ground that the map drew when the view shares its coordinate system.
	*
	* When `wrapped` is true, each longitude stays between -180 and 180. When
	* it's false, a longitude can fall outside that range, to show which copy of
	* the world the point is in.
	*
	* See `mln_map_lat_lngs_for_pixels` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/view_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` until `RuntimeHandle.createMap()` completes with
	*   `Status.ok`.
	* - `Status.invalidArgument` when `view` or a point is invalid.
	*/
	latLngsForPixels(view, points, wrapped) {
		return native.mln_map_lat_lngs_for_pixels(this.id, view, points, wrapped);
	}
	/**
	* Finds the coordinates of world-square points in `view`'s projection, or in
	* the map's current projection when `view` is null.
	*
	* When `wrapped` is true and the projection wraps, each longitude stays
	* between -180 and 180. When `wrapped` is false, a longitude can fall outside
	* that range to show which copy of the world the point is in.
	*
	* See `mln_map_lat_lngs_for_world_points` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/view_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` until `RuntimeHandle.createMap()` completes with
	*   `Status.ok`.
	* - `Status.invalidArgument` when `view` is invalid or the projection has no
	*   coordinate at a point.
	*/
	latLngsForWorldPoints(view, points, wrapped) {
		return native.mln_map_lat_lngs_for_world_points(this.id, view, points, wrapped);
	}
	/**
	* Lists the layers of the map's style, from bottom to top.
	*
	* See `mln_map_list_style_layers` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	listStyleLayers() {
		return query((completion) => native.mln_map_list_style_layers(this.id, completion));
	}
	/**
	* Lists the sources of the map's style as a JSON object, whose members are
	* the sources' IDs and their source objects, as
	* `MapHandle.getStyleSourceJson()` reports them, in the style's order.
	*
	* See `mln_map_list_style_sources` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	listStyleSources() {
		return query((completion) => native.mln_map_list_style_sources(this.id, completion));
	}
	/**
	* Moves a layer of the map's style below the layer named `beforeLayerId`, or
	* above every layer when `beforeLayerId` is empty.
	*
	* See `mln_map_move_style_layer` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no layer named `layerId` or
	*   `beforeLayerId`.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	moveStyleLayer(layerId, beforeLayerId) {
		return command((completion) => native.mln_map_move_style_layer(this.id, layerId, beforeLayerId, completion));
	}
	/**
	* Finds the screen points of coordinates in `view`, or in the map's current
	* view when `view` is null.
	*
	* When `view` is null, converts in the map's view as of its latest snapshot
	* (`MapHandle.getSnapshot()`). Otherwise converts in `view` (such as a frame
	* result's or snapshot's), resolving any projection named in
	* `view->projection` against `map`'s registry. Over terrain, coordinates
	* convert on the ground that the map drew when the view shares its coordinate
	* system.
	*
	* Each point is in the copy of the world nearest the camera's center. On a
	* globe, a coordinate on the far side also gets a point;
	* `MapHandle.getLocationInfo()` with `ViewLocationInfoField.occluded` says
	* whether the globe hides it.
	*
	* See `mln_map_pixels_for_lat_lngs` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/view_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` until `RuntimeHandle.createMap()` completes with
	*   `Status.ok`.
	* - `Status.invalidArgument` when `view` or a coordinate is invalid.
	*/
	pixelsForLatLngs(view, coordinates) {
		return native.mln_map_pixels_for_lat_lngs(this.id, view, coordinates);
	}
	/**
	* Finds the features that the map drew in an area of the screen.
	*
	* The query reads the last frame that the map rendered. A feature that
	* several layers draw appears once for each layer. The topmost layer's
	* features come first, and the bottom layer's last.
	*
	* See `mln_map_query_rendered_features` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/query_8h.html).
	*/
	queryRenderedFeatures(geometry, options) {
		return query((completion) => native.mln_map_query_rendered_features(this.id, geometry, options, completion));
	}
	/**
	* Finds the features of the source named `sourceId`.
	*
	* The query covers only the tiles that the source has loaded for the current
	* view. A source loads tiles only while a visible layer uses it.
	*
	* See `mln_map_query_source_features` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/query_8h.html).
	*/
	querySourceFeatures(sourceId, options) {
		return query((completion) => native.mln_map_query_source_features(this.id, sourceId, options, completion));
	}
	/**
	* Reads the pixels of the last frame that the map rendered.
	*
	* See `mln_map_read_texture` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/texture_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when the map's render capabilities lack
	*   `RenderCapabilityFlag.readback`.
	* - `Status.invalidState` when the map hasn't rendered a frame since its
	*   target attached, resized, or changed.
	*/
	readTexture() {
		return query((completion) => native.mln_map_read_texture(this.id, completion));
	}
	/**
	* Frees memory that the map's renderer can rebuild, such as caches. Shaders
	* that failed to build are built again when the map next draws them, which
	* the freed memory may let succeed.
	*
	* See `mln_map_reduce_memory_use` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.targetLost` when the map loses its target before the work runs.
	*/
	reduceMemoryUse() {
		return run((completion) => native.mln_map_reduce_memory_use(this.id, completion));
	}
	/**
	* Releases the map, detaching any attached render target first.
	*
	* Pending frame demands finish with `RenderResult.targetNotReady`. Once the
	* release completes, the library no longer uses your graphics objects.
	*
	* A target driven by `RenderDriverKind.callerGraphicsThread` detaches at your
	* next `MapHandle.serviceDriverWork()`, so keep servicing it until the
	* release completes. When the target isn't attached, such as while it
	* attaches or after it fails, the release abandons it as
	* `MapHandle.abandonTarget()` does.
	*
	* See `mln_map_release` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` while you hold one of the map's acquired frames.
	*   Release or dispose of them first.
	*/
	release() {
		return closeAsync(this, (handle, token) => submitRun((completion) => native.mln_map_release(handle, token, completion)));
	}
	/**
	* Lets go of the map's surface or textures, and keeps the rest of the
	* attached renderer.
	*
	* Use it when the platform takes a surface away, such as when your app goes
	* to the background. Release every acquired frame first. Frame demands that
	* are still pending, and later ones until you give the map a new target,
	* finish with `RenderResult.targetNotReady`. Once the release of a window or
	* surface completes, you can destroy it. An Android or OpenHarmony window can
	* go away sooner, as `AndroidWindowTarget` and `OhosWindowTarget` say.
	*
	* For a borrowed ring, the release completes with an `GpuSync` of
	* `RenderCapabilities.producerSyncKind`, or `GpuSyncKind.cpuComplete` when
	* the map has no textures since an earlier release. Wait for it before you
	* reuse or destroy the textures, as you wait for an acquired frame's producer
	* sync: for `GpuSyncKind.queueOrder`, destroy them once work that you submit
	* to the queue after the completion has finished. The map's GPU work on the
	* textures, and its waits for the consumer syncs that you released its frames
	* with, end there, so keep those syncs until then too. The map keeps nothing
	* of the released textures: a texture that a later target gives it again is a
	* new one, even one that you disposed of a frame of. For another target, the
	* completion has no value.
	*
	* See `mln_map_release_target` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when the map renders offscreen.
	* - `Status.invalidState` when the map has no attached target.
	* - `Status.targetLost` when the map loses its target before the release
	*   runs.
	* - `Status.nativeError` when the map can't submit its work on a borrowed
	*   ring's textures. It keeps them then.
	*/
	releaseTarget() {
		return query((completion) => native.mln_map_release_target(this.id, completion));
	}
	/**
	* Removes the feature state that `selector` selects.
	*
	* See `mln_map_remove_feature_state` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	removeFeatureState(selector) {
		return command((completion) => native.mln_map_remove_feature_state(this.id, selector, completion));
	}
	/**
	* Removes an image from the map's style.
	*
	* See `mln_map_remove_style_image` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no image named `imageId`.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	removeStyleImage(imageId) {
		return command((completion) => native.mln_map_remove_style_image(this.id, imageId, completion));
	}
	/**
	* Removes a layer from the map's style.
	*
	* See `mln_map_remove_style_layer` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no layer named `layerId`.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	removeStyleLayer(layerId) {
		return command((completion) => native.mln_map_remove_style_layer(this.id, layerId, completion));
	}
	/**
	* Removes a source from the map's style.
	*
	* See `mln_map_remove_style_source` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no source named `sourceId`.
	* - `Status.invalidState` when a layer still uses the source, or while the
	*   style isn't loaded, as `MapHandle.setStyle()` describes.
	*/
	removeStyleSource(sourceId) {
		return command((completion) => native.mln_map_remove_style_source(this.id, sourceId, completion));
	}
	/**
	* Ends the map's pending frame demands and waits for its earlier render work.
	*
	* Frame demands that haven't started, including those that wait for a map
	* update, finish with `RenderResult.noUpdate`.
	*
	* See `mln_map_render_barrier` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.targetLost` when the map loses its target before the barrier
	*   runs.
	*/
	renderBarrier() {
		return run((completion) => native.mln_map_render_barrier(this.id, completion));
	}
	/**
	* Renders a new frame of a continuous map, even when nothing changed.
	*
	* See `mln_map_request_repaint` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	requestRepaint() {
		return command((completion) => native.mln_map_request_repaint(this.id, completion));
	}
	/**
	* Renders a still image of a static or tile map.
	*
	* The map draws the image to its attached target once every resource that the
	* image needs has loaded. While the image waits, the map holds a demand of
	* its own for it, whose frame result carries
	* `FRAME_DEMAND_TOKEN_STILL_IMAGE`:
	*
	* - It waits for the map to load what the image needs, and while every
	*   texture of a borrowed ring holds a frame.
	* - It finishes with the image's frame, and the image completes once that
	*   frame's result is queued. Frames of your own demands complete no image.
	* - Your demands never replace it, nor it them.
	* - `MapHandle.renderBarrier()` ends it with `RenderResult.noUpdate`, and a
	*   detach or `MapHandle.releaseTarget()` ends it with
	*   `RenderResult.targetNotReady`. The image gets a new demand once the
	*   barrier runs, the map has a target again, or the next target attaches.
	* - An image that fails ends its demand with `RenderResult.noUpdate`.
	*
	* See `mln_map_request_still_image` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.cancelled` when the map is released before the image is done.
	* - `Status.nativeError` when the style or a resource that the image needs
	*   fails to load, or rendering the image fails on the GPU.
	*/
	requestStillImage() {
		return run((completion) => native.mln_map_request_still_image(this.id, completion));
	}
	/**
	* Sets the map's size and scale factor, and resizes any attached render
	* target.
	*
	* The map keeps its loaded tiles, and draws its next frame at the new size
	* and scale factor. When a target is attached, you can call this once
	* `MapHandle.attachTarget()` returns; while the attach runs, the resize waits
	* for it to complete. An exported ring gets textures of the new size, while
	* already-acquired frames keep their textures until you release or dispose of
	* them.
	*
	* See `mln_map_resize` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when the attached target is a borrowed ring. Give it
	*   new textures of the new size with `MapHandle.setTarget()` instead.
	* - `Status.invalidState` when the map's attached target is detaching or
	*   failed.
	* - `Status.targetLost` when the attached target is lost before the resize
	*   applies.
	*/
	resize(extent) {
		return command((completion) => native.mln_map_resize(this.id, extent, completion));
	}
	/**
	* Runs the map's ready graphics work on your graphics thread.
	*
	* Use it with `RenderDriverKind.callerGraphicsThread`, and call it from the
	* same thread every time. Call it each time
	* `RenderAttachOptions.driverWorkWake` is called, even while you demand no
	* frames, until a detach, release, or disposal finishes. It returns once no
	* work is ready.
	*
	* It accepts a released or disposed map until its target teardown finishes.
	*
	* See `mln_map_service_driver_work` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.busy` when called while a service of the map already runs on this
	*   thread, from a callback that the service runs.
	*/
	serviceDriverWork() {
		native.mln_map_service_driver_work(this.id);
	}
	/**
	* Merges `state` into the state of a feature.
	*
	* `state` is a JSON object. Its keys replace the same keys in the feature's
	* state, and the other keys stay.
	*
	* The map keeps the state until it is removed, its source leaves the style,
	* or a style loads. `MapHandle.removeStyleSource()` removes the state of the
	* source's features, and a style that loads removes the state of every
	* source, so a later source with the same ID starts with no state. To set
	* state for a new style's sources, wait until `MapHandle.setStyle()`
	* completes. The style load removes state set before then.
	*
	* See `mln_map_set_feature_state` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	setFeatureState(selector, state) {
		return command((completion) => native.mln_map_set_feature_state(this.id, selector, state, completion));
	}
	/**
	* Paces the map's frames to the display.
	*
	* At the first display refresh after the map has something new to draw (or
	* immediately when an update lands just after an active follow-up refresh),
	* the library demands a frame without flags and with
	* `FRAME_DEMAND_TOKEN_PACED`, unless you demanded one first. Each call
	* replaces the map's pacing, and a null `options` stops it. You can call it
	* once `MapHandle.attachTarget()` returns.
	*
	* On iOS, macOS, and tvOS, the library uses a `CADisplayLink` on a thread of
	* its own. With `FramePacingOptions.view`, call it on the main thread. The
	* library asks the system for the frame rate limit's refresh rate, or without
	* a limit, for up to the display's highest. On iPhone, a rate above 60 needs
	* `CADisableMinimumFrameDurationOnPhone` in the app's `Info.plist`.
	*
	* On Android, the library uses `AChoreographer` on a thread of its own, from
	* any thread. `AChoreographer` can stop while the phone's display is off,
	* even while a Surface on another display, such as an Android Auto
	* projection, still shows the map. The library then keeps demanding frames
	* from a timer on that thread, within the frame rate limit, until vsyncs
	* arrive again.
	*
	* On OpenHarmony, the library uses `OH_NativeVSync`, from any thread.
	*
	* See `mln_map_set_frame_pacing` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `options` sets `maximum_frames_per_second`
	*   to 0, or sets `view` to null.
	* - `Status.unsupported` on the other platforms, such as visionOS, Linux, and
	*   Windows, where the library has no source of display refreshes, on macOS
	*   before 14, and when `options` sets `view` on a platform other than macOS,
	*   iOS, and tvOS.
	* - `Status.targetLost` or `Status.nativeError`, as
	*   `RenderSnapshot.failureStatus` reports, when rendering has failed.
	* - `Status.invalidState` when the map has no attached target, when you
	*   attached it with a redraw wake, or detached or abandoned it, and when
	*   `options` sets `view` off the main thread or, on iOS and tvOS, to a view
	*   in no window.
	* - `Status.nativeError` on iOS, macOS, and tvOS when the system has no
	*   display to follow, and on Android and OpenHarmony when the system can't
	*   report the display's refreshes to the process.
	*/
	setFramePacing(options) {
		native.mln_map_set_frame_pacing(this.id, options);
	}
	/**
	* Places the camera at a position and orientation in space.
	*
	* The map adjusts them to a camera that it can show. It stops running camera
	* animations first, and their end handlers report
	* `CameraTransitionOutcome.cancelled`.
	*
	* See `mln_map_set_free_camera_options` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	setFreeCameraOptions(options) {
		return command((completion) => native.mln_map_set_free_camera_options(this.id, options, completion));
	}
	/**
	* Replaces the data of a GeoJSON source with `data`: GeoJSON text, or a URL
	* that the source loads its data from.
	*
	* GeoJSON text is a feature collection, feature, or geometry. The library
	* prepares it for the source with the source's options, off the threads that
	* the caller and the runtime use, and the command completes once the source
	* holds it. Later commands don't wait for it. While the source is still
	* preparing earlier data, only the newest data waits to follow it.
	*
	* With synchronous tiling on, as `StyleSourceOptions` describes, the command
	* prepares the text before later commands run, so the data shows in the next
	* frame.
	*
	* A URL cancels the text that waits to follow the data being prepared.
	*
	* See `mln_map_set_geo_json_source_data` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `data` has an unknown kind, or an empty URL
	*   or text.
	* - `Status.notFound` when the style has no source named `sourceId`.
	* - `Status.invalidArgument` when the source named `sourceId` isn't a GeoJSON
	*   source, when the text isn't valid GeoJSON, or when the source clusters
	*   and the text isn't a feature collection of points. The source keeps its
	*   data.
	* - `Status.cancelled` when newer data for the source replaces the text while
	*   it waits, or when a URL, the source's removal, a style load, or the map's
	*   release replaces the source's data before the text is ready.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	setGeoJsonSourceData(sourceId, data) {
		return command((completion) => native.mln_map_set_geo_json_source_data(this.id, sourceId, data, completion));
	}
	/**
	* Sets a value that the style's `global-state`
	* &#91;expressions&#93;(https://maplibre.org/maplibre-style-spec/expressions/)
	* read.
	*
	* See `mln_map_set_global_state_property` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	setGlobalStateProperty(propertyName, value) {
		return command((completion) => native.mln_map_set_global_state_property(this.id, propertyName, value, completion));
	}
	/**
	* Changes the map's settings.
	*
	* Settings that `options` doesn't set keep their current values. They're the
	* map's, so they stay when a style loads. When the camera is outside new
	* limits, it moves inside them. `MapHandle.getSnapshot()` reads the settings
	* back.
	*
	* See `mln_map_set_options` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument`, changing nothing, when the minimum zoom would
	*   be above the maximum zoom, the minimum pitch above the maximum pitch, or
	*   the maximum zoom below the lowest zoom the map can show at its size with
	*   the new settings.
	*/
	setOptions(options) {
		return withRegistrations((registrations) => command((completion) => {
			native.mln_map_set_options(this.id, options, completion);
			registrations.commit(rootsOf(this));
		}));
	}
	/**
	* Loads the map's style from `style`, a style document's URL or its JSON.
	*
	* The command completes once the style document has loaded and parsed. The
	* style's sources, sprites, and glyphs then load in the background.
	*
	* The map's style is loaded from the time a style document parses until the
	* next call to this function. While the style isn't loaded, the commands that
	* change it complete with `Status.invalidState`. To change a new map's style
	* without a style document, first load an empty style, such as
	* `{"version":8,"sources":{},"layers":[]}`.
	*
	* See `mln_map_set_style` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `style` has an unknown kind, or an empty
	*   URL or text.
	* - `Status.nativeError` when the style document at a URL fails to load or
	*   isn't a valid style.
	* - `Status.invalidArgument` when style JSON text isn't a valid style. The
	*   map keeps its current style.
	* - `Status.cancelled` when the map is released, or another call to this
	*   function loads another style, before the style document parses.
	*/
	setStyle(style) {
		return command((completion) => native.mln_map_set_style(this.id, style, completion));
	}
	/**
	* Adds an image to the map's style, or replaces the image named `imageId`.
	*
	* See `mln_map_set_style_image` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	setStyleImage(imageId, image, options) {
		return command((completion) => native.mln_map_set_style_image(this.id, imageId, image, options, completion));
	}
	/**
	* Sets a property of a layer in the map's style.
	*
	* `propertyName` is one of the layer's layout or paint
	* &#91;properties&#93;(https://maplibre.org/maplibre-style-spec/layers/),
	* `filter`, `minzoom`, `maxzoom`, `source`, or `source-layer`, or an
	* extension's member, named `<namespace>:<name>`. A null `value` resets any
	* of these but `source` and `source-layer` to its default.
	*
	* See `mln_map_set_style_layer_property` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no layer named `layerId`.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	setStyleLayerProperty(layerId, propertyName, value) {
		return command((completion) => native.mln_map_set_style_layer_property(this.id, layerId, propertyName, value, completion));
	}
	/**
	* Sets a &#91;root
	* property&#93;(https://maplibre.org/maplibre-style-spec/root/) of the map's
	* style, such as `light`, `sky`, `projection`, or `terrain`, without
	* reloading the style.
	*
	* `propertyName` is a root property other than `sources` and `layers`, which
	* the source and layer calls change, or an extension's member, named
	* `<namespace>:<name>`. A null `value` resets the property to its default, as
	* if the style didn't set it.
	*
	* See `mln_map_set_style_root_property` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `propertyName` isn't a root property, is
	*   `sources` or `layers`, or when `value` isn't a valid value for it.
	* - `Status.unsupported` when the library can't change the property while the
	*   style is loaded. Load a style that sets it instead.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	setStyleRootProperty(propertyName, value) {
		return command((completion) => native.mln_map_set_style_root_property(this.id, propertyName, value, completion));
	}
	/**
	* Changes the settings of a source that `options` sets, and keeps the others.
	*
	* See `mln_map_set_style_source_options` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.notFound` when the style has no source named `sourceId`.
	* - `Status.invalidArgument` when `options` sets synchronous tiling and the
	*   source isn't a GeoJSON source. The source keeps its settings.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	setStyleSourceOptions(sourceId, options) {
		return command((completion) => native.mln_map_set_style_source_options(this.id, sourceId, options, completion));
	}
	/**
	* Replaces the window, surface, or ring that `map` renders to, and resizes
	* the map to it.
	*
	* Use it to give the map a target again after `MapHandle.releaseTarget()`, to
	* move it to another window or surface, or to give a ring new textures, such
	* as of a new size. The map renders to `target` with the device that it
	* attached with. Once the replacement completes, the map no longer uses the
	* old target. A borrowed ring takes only a ring of the kind it attached with,
	* with as many textures, with depth textures only when it attached with them,
	* and with the same formats, final layouts, and owner. An exported ring takes
	* only an exported ring of the kind it attached with, with as many textures,
	* and allocates new ones of `target`'s size. Release every acquired frame of
	* a ring first. For a borrowed ring, the replacement completes with an
	* `GpuSync`: wait for it before you reuse or destroy the textures that the
	* new ring doesn't have, as `MapHandle.releaseTarget()` says. When it lets go
	* of no textures, such as after a release, the sync is
	* `GpuSyncKind.cpuComplete`. For another target, the completion has no value.
	*
	* See `mln_map_set_target` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/render__target_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when a ring gets more or fewer textures than it
	*   attached with, a borrowed ring gets depth textures but not one for each
	*   texture, or an exported ring gets export kinds without its own.
	* - `Status.invalidState` when the map has no attached target, or a window is
	*   minimized or has no client area.
	* - `Status.unsupported` when the map renders offscreen, when `target` is
	*   offscreen, when a map that presents gets a ring, a borrowed ring gets
	*   anything else, or an exported ring gets anything else, or when no backend
	*   of this build renders to the target's kind.
	* - `Status.invalidState` when a window was minimized or had no client area
	*   when the replacement ran.
	* - `Status.unsupported` when the map's device can't render to `target`, the
	*   new target needs a different color format or pre-rotation support than
	*   the old one, or a borrowed ring's new textures differ from the old ones
	*   in their formats, final layouts, or owner, or in having depth textures.
	*   Detach and attach a new target instead.
	* - `Status.nativeError` when the library can't render to the new target.
	*/
	setTarget(target) {
		return query((completion) => native.mln_map_set_target(this.id, target, completion));
	}
	/**
	* Moves the camera, at once or with an animation.
	*
	* Camera fields that `update` doesn't set keep their values, and the update
	* stops any running animation of the fields it sets. The function finishes
	* when the map applies the update, before an animation ends. To learn when an
	* animation ends, set an `CameraTransitionHandler` in its animation options.
	*
	* See `mln_map_update_camera` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	updateCamera(update) {
		return withRegistrations((registrations) => command((completion) => {
			native.mln_map_update_camera(this.id, update, completion);
			registrations.commit(rootsOf(this));
		}));
	}
	/**
	* Changes what `options` sets of an image source: its corners, and its image,
	* from a URL or from pixels. The source keeps what `options` doesn't set.
	*
	* See `mln_map_update_image_source` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `options` sets both a URL and an image, an
	*   empty URL, a number of corners other than four, or an invalid image.
	* - `Status.notFound` when the style has no source named `sourceId`.
	* - `Status.invalidArgument` when the source named `sourceId` isn't an image
	*   source. The source keeps its corners and image.
	* - `Status.invalidState` while the style isn't loaded, as
	*   `MapHandle.setStyle()` describes.
	*/
	updateImageSource(sourceId, options) {
		return command((completion) => native.mln_map_update_image_source(this.id, sourceId, options, completion));
	}
	/**
	* Finds the world-square points of coordinates in `view`'s projection, or in
	* the map's current projection when `view` is null.
	*
	* Components are NaN where the projection has no place for a coordinate.
	*
	* See `mln_map_world_points_for_lat_lngs` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/view_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` until `RuntimeHandle.createMap()` completes with
	*   `Status.ok`.
	* - `Status.invalidArgument` when `view` or a coordinate is invalid.
	*/
	worldPointsForLatLngs(view, coordinates) {
		return native.mln_map_world_points_for_lat_lngs(this.id, view, coordinates);
	}
};
defineDisposers(MapHandle, "release", "dispose");
var _owner = /* @__PURE__ */ new WeakMap();
/**
* The commands of a {@link MapHandle} that discard their outcomes:
* each returns once native code accepts it and allocates no completion.
* A later completion on the same map fences them.
*/
var MapHandleDiscarding = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, owner) {
		_classPrivateFieldInitSpec(this, _owner, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_owner, this, owner);
	}
	/**
	* Adds a layer to the map's style.
	*
	* `layerJson` is a
	* &#91;layer&#93;(https://maplibre.org/maplibre-style-spec/layers/) object.
	* The layer goes below the layer named `beforeLayerId`, or above every layer
	* when `beforeLayerId` is empty.
	*
	* See `mln_map_add_style_layer_json` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	addStyleLayerJson(layerJson, beforeLayerId) {
		native.mln_map_add_style_layer_json(_classPrivateFieldGet2(_owner, this).id, layerJson, beforeLayerId, void 0);
	}
	/**
	* Adds a source to the map's style.
	*
	* `sourceJson` is a
	* &#91;source&#93;(https://maplibre.org/maplibre-style-spec/sources/) object.
	* An image source without a `url` shows nothing until
	* `MapHandle.updateImageSource()` gives it an image or a URL, and a GeoJSON
	* source without `data` shows nothing until
	* `MapHandle.setGeoJsonSourceData()` gives it data.
	*
	* See `mln_map_add_style_source_json` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	addStyleSourceJson(sourceId, sourceJson) {
		native.mln_map_add_style_source_json(_classPrivateFieldGet2(_owner, this).id, sourceId, sourceJson, void 0);
	}
	/**
	* Moves the camera relative to where it is.
	*
	* `delta` can pan the map's content by an offset on the screen, scale the
	* zoom, and add to the bearing and pitch. An anchor keeps one screen point in
	* place while the scale, bearing, or pitch changes. An anchor needs one of
	* those changes, and combines with an offset only when the delta has no
	* animation. The function finishes when the map applies the delta, before an
	* animation ends.
	*
	* A delta that replaces an animated one starts from where that animation left
	* the camera, so the rest of the replaced change never happens. To reach an
	* exact camera, use `MapHandle.updateCamera()`.
	*
	* See `mln_map_apply_camera_delta` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	applyCameraDelta(delta) {
		withRegistrations((registrations) => {
			native.mln_map_apply_camera_delta(_classPrivateFieldGet2(_owner, this).id, delta, void 0);
			registrations.commit(rootsOf(_classPrivateFieldGet2(_owner, this)));
		});
	}
	/**
	* Holds back the map's changes from rendering until
	* `MapHandle.endCommandGroup()`, so they show in the same frame.
	*
	* Groups nest, and the changes render when the outermost group ends.
	*
	* See `mln_map_begin_command_group` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	beginCommandGroup() {
		native.mln_map_begin_command_group(_classPrivateFieldGet2(_owner, this).id, void 0);
	}
	/**
	* Stops running camera animations where they are.
	*
	* With a null `transitionId`, it stops every animation. Otherwise it stops
	* the animations whose animation options set that transition ID, and the
	* others keep running. The end handler of each stopped animation reports
	* `CameraTransitionOutcome.cancelled`.
	*
	* See `mln_map_cancel_camera_transitions` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	cancelCameraTransitions(transitionId) {
		native.mln_map_cancel_camera_transitions(_classPrivateFieldGet2(_owner, this).id, transitionId, void 0);
	}
	/**
	* Ends the group that `MapHandle.beginCommandGroup()` began.
	*
	* See `mln_map_end_command_group` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	endCommandGroup() {
		native.mln_map_end_command_group(_classPrivateFieldGet2(_owner, this).id, void 0);
	}
	/**
	* Moves the camera to fit `area` in the map's view, at once or with an
	* animation.
	*
	* The camera is the one that `MapHandle.cameraForArea()` computes after the
	* commands sent before this one apply. The function finishes when the map
	* applies the change, before an animation ends.
	*
	* See `mln_map_fit_camera` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	fitCamera(area, update) {
		withRegistrations((registrations) => {
			native.mln_map_fit_camera(_classPrivateFieldGet2(_owner, this).id, area, update, void 0);
			registrations.commit(rootsOf(_classPrivateFieldGet2(_owner, this)));
		});
	}
	/**
	* Invalidates host-dependent expression functions on `map` so affected style
	* properties, color ramps, and tiled layouts re-evaluate on the next frame.
	*
	* Pass `function_count == 0` (`functionNames` may be null) to invalidate all
	* host-dependent expression functions on `map`. Otherwise, only properties,
	* color ramps, and tiled sources referencing at least one named function are
	* invalidated.
	*
	* See `mln_map_invalidate_expression_functions` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	invalidateExpressionFunctions(functionNames) {
		native.mln_map_invalidate_expression_functions(_classPrivateFieldGet2(_owner, this).id, functionNames, void 0);
	}
	/**
	* Makes a plugin source load tiles anew.
	*
	* `SourceTileSelection & { kind: "all" }` clears every live and cached tile
	* of the source, so they load anew. A tile or region makes the source ask
	* again for the tiles it selects that the map still needs.
	*
	* See `mln_map_invalidate_source_tiles` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/plugin__source_8h.html).
	*/
	invalidateSourceTiles(sourceId, tiles) {
		native.mln_map_invalidate_source_tiles(_classPrivateFieldGet2(_owner, this).id, sourceId, tiles, void 0);
	}
	/**
	* Moves a layer of the map's style below the layer named `beforeLayerId`, or
	* above every layer when `beforeLayerId` is empty.
	*
	* See `mln_map_move_style_layer` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	moveStyleLayer(layerId, beforeLayerId) {
		native.mln_map_move_style_layer(_classPrivateFieldGet2(_owner, this).id, layerId, beforeLayerId, void 0);
	}
	/**
	* Removes the feature state that `selector` selects.
	*
	* See `mln_map_remove_feature_state` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	removeFeatureState(selector) {
		native.mln_map_remove_feature_state(_classPrivateFieldGet2(_owner, this).id, selector, void 0);
	}
	/**
	* Removes an image from the map's style.
	*
	* See `mln_map_remove_style_image` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	removeStyleImage(imageId) {
		native.mln_map_remove_style_image(_classPrivateFieldGet2(_owner, this).id, imageId, void 0);
	}
	/**
	* Removes a layer from the map's style.
	*
	* See `mln_map_remove_style_layer` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	removeStyleLayer(layerId) {
		native.mln_map_remove_style_layer(_classPrivateFieldGet2(_owner, this).id, layerId, void 0);
	}
	/**
	* Removes a source from the map's style.
	*
	* See `mln_map_remove_style_source` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	removeStyleSource(sourceId) {
		native.mln_map_remove_style_source(_classPrivateFieldGet2(_owner, this).id, sourceId, void 0);
	}
	/**
	* Renders a new frame of a continuous map, even when nothing changed.
	*
	* See `mln_map_request_repaint` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	requestRepaint() {
		native.mln_map_request_repaint(_classPrivateFieldGet2(_owner, this).id, void 0);
	}
	/**
	* Sets the map's size and scale factor, and resizes any attached render
	* target.
	*
	* The map keeps its loaded tiles, and draws its next frame at the new size
	* and scale factor. When a target is attached, you can call this once
	* `MapHandle.attachTarget()` returns; while the attach runs, the resize waits
	* for it to complete. An exported ring gets textures of the new size, while
	* already-acquired frames keep their textures until you release or dispose of
	* them.
	*
	* See `mln_map_resize` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` when the attached target is a borrowed ring. Give it
	*   new textures of the new size with `MapHandle.setTarget()` instead.
	* - `Status.invalidState` when the map's attached target is detaching or
	*   failed.
	*/
	resize(extent) {
		native.mln_map_resize(_classPrivateFieldGet2(_owner, this).id, extent, void 0);
	}
	/**
	* Merges `state` into the state of a feature.
	*
	* `state` is a JSON object. Its keys replace the same keys in the feature's
	* state, and the other keys stay.
	*
	* The map keeps the state until it is removed, its source leaves the style,
	* or a style loads. `MapHandle.removeStyleSource()` removes the state of the
	* source's features, and a style that loads removes the state of every
	* source, so a later source with the same ID starts with no state. To set
	* state for a new style's sources, wait until `MapHandle.setStyle()`
	* completes. The style load removes state set before then.
	*
	* See `mln_map_set_feature_state` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	setFeatureState(selector, state) {
		native.mln_map_set_feature_state(_classPrivateFieldGet2(_owner, this).id, selector, state, void 0);
	}
	/**
	* Places the camera at a position and orientation in space.
	*
	* The map adjusts them to a camera that it can show. It stops running camera
	* animations first, and their end handlers report
	* `CameraTransitionOutcome.cancelled`.
	*
	* See `mln_map_set_free_camera_options` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	setFreeCameraOptions(options) {
		native.mln_map_set_free_camera_options(_classPrivateFieldGet2(_owner, this).id, options, void 0);
	}
	/**
	* Replaces the data of a GeoJSON source with `data`: GeoJSON text, or a URL
	* that the source loads its data from.
	*
	* GeoJSON text is a feature collection, feature, or geometry. The library
	* prepares it for the source with the source's options, off the threads that
	* the caller and the runtime use, and the command completes once the source
	* holds it. Later commands don't wait for it. While the source is still
	* preparing earlier data, only the newest data waits to follow it.
	*
	* With synchronous tiling on, as `StyleSourceOptions` describes, the command
	* prepares the text before later commands run, so the data shows in the next
	* frame.
	*
	* A URL cancels the text that waits to follow the data being prepared.
	*
	* See `mln_map_set_geo_json_source_data` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `data` has an unknown kind, or an empty URL
	*   or text.
	*/
	setGeoJsonSourceData(sourceId, data) {
		native.mln_map_set_geo_json_source_data(_classPrivateFieldGet2(_owner, this).id, sourceId, data, void 0);
	}
	/**
	* Sets a value that the style's `global-state`
	* &#91;expressions&#93;(https://maplibre.org/maplibre-style-spec/expressions/)
	* read.
	*
	* See `mln_map_set_global_state_property` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	setGlobalStateProperty(propertyName, value) {
		native.mln_map_set_global_state_property(_classPrivateFieldGet2(_owner, this).id, propertyName, value, void 0);
	}
	/**
	* Changes the map's settings.
	*
	* Settings that `options` doesn't set keep their current values. They're the
	* map's, so they stay when a style loads. When the camera is outside new
	* limits, it moves inside them. `MapHandle.getSnapshot()` reads the settings
	* back.
	*
	* See `mln_map_set_options` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*/
	setOptions(options) {
		withRegistrations((registrations) => {
			native.mln_map_set_options(_classPrivateFieldGet2(_owner, this).id, options, void 0);
			registrations.commit(rootsOf(_classPrivateFieldGet2(_owner, this)));
		});
	}
	/**
	* Loads the map's style from `style`, a style document's URL or its JSON.
	*
	* The command completes once the style document has loaded and parsed. The
	* style's sources, sprites, and glyphs then load in the background.
	*
	* The map's style is loaded from the time a style document parses until the
	* next call to this function. While the style isn't loaded, the commands that
	* change it complete with `Status.invalidState`. To change a new map's style
	* without a style document, first load an empty style, such as
	* `{"version":8,"sources":{},"layers":[]}`.
	*
	* See `mln_map_set_style` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `style` has an unknown kind, or an empty
	*   URL or text.
	*/
	setStyle(style) {
		native.mln_map_set_style(_classPrivateFieldGet2(_owner, this).id, style, void 0);
	}
	/**
	* Adds an image to the map's style, or replaces the image named `imageId`.
	*
	* See `mln_map_set_style_image` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	setStyleImage(imageId, image, options) {
		native.mln_map_set_style_image(_classPrivateFieldGet2(_owner, this).id, imageId, image, options, void 0);
	}
	/**
	* Sets a property of a layer in the map's style.
	*
	* `propertyName` is one of the layer's layout or paint
	* &#91;properties&#93;(https://maplibre.org/maplibre-style-spec/layers/),
	* `filter`, `minzoom`, `maxzoom`, `source`, or `source-layer`, or an
	* extension's member, named `<namespace>:<name>`. A null `value` resets any
	* of these but `source` and `source-layer` to its default.
	*
	* See `mln_map_set_style_layer_property` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	setStyleLayerProperty(layerId, propertyName, value) {
		native.mln_map_set_style_layer_property(_classPrivateFieldGet2(_owner, this).id, layerId, propertyName, value, void 0);
	}
	/**
	* Sets a &#91;root
	* property&#93;(https://maplibre.org/maplibre-style-spec/root/) of the map's
	* style, such as `light`, `sky`, `projection`, or `terrain`, without
	* reloading the style.
	*
	* `propertyName` is a root property other than `sources` and `layers`, which
	* the source and layer calls change, or an extension's member, named
	* `<namespace>:<name>`. A null `value` resets the property to its default, as
	* if the style didn't set it.
	*
	* See `mln_map_set_style_root_property` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	setStyleRootProperty(propertyName, value) {
		native.mln_map_set_style_root_property(_classPrivateFieldGet2(_owner, this).id, propertyName, value, void 0);
	}
	/**
	* Changes the settings of a source that `options` sets, and keeps the others.
	*
	* See `mln_map_set_style_source_options` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*/
	setStyleSourceOptions(sourceId, options) {
		native.mln_map_set_style_source_options(_classPrivateFieldGet2(_owner, this).id, sourceId, options, void 0);
	}
	/**
	* Moves the camera, at once or with an animation.
	*
	* Camera fields that `update` doesn't set keep their values, and the update
	* stops any running animation of the fields it sets. The function finishes
	* when the map applies the update, before an animation ends. To learn when an
	* animation ends, set an `CameraTransitionHandler` in its animation options.
	*
	* See `mln_map_update_camera` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/camera_8h.html).
	*/
	updateCamera(update) {
		withRegistrations((registrations) => {
			native.mln_map_update_camera(_classPrivateFieldGet2(_owner, this).id, update, void 0);
			registrations.commit(rootsOf(_classPrivateFieldGet2(_owner, this)));
		});
	}
	/**
	* Changes what `options` sets of an image source: its corners, and its image,
	* from a URL or from pixels. The source keeps what `options` doesn't set.
	*
	* See `mln_map_update_image_source` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `options` sets both a URL and an image, an
	*   empty URL, a number of corners other than four, or an invalid image.
	*/
	updateImageSource(sourceId, options) {
		native.mln_map_update_image_source(_classPrivateFieldGet2(_owner, this).id, sourceId, options, void 0);
	}
};
/**
* An immutable registry of layer types, source types, expression functions, and
* projections.
*
* Runtimes created with the registry keep their own reference to it, and keep
* running after you dispose of it.
*
* See `mln_registry` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var RegistryHandle = class extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "RegistryHandle", { registrations });
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_registry_dispose(handle, token));
	}
};
defineDisposers(RegistryHandle, void 0, "dispose");
/**
* A builder that collects style and rendering registrations for a registry.
*
* Dispose of it even after `RegistryBuilderHandle.build()` succeeds.
*
* See `mln_registry_builder` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var RegistryBuilderHandle = class RegistryBuilderHandle extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "RegistryBuilderHandle", { registrations });
	}
	/**
	* Builds an immutable registry from `builder`.
	*
	* On `Status.ok`, the builder's registrations move into the new registry.
	*
	* See `mln_registry_builder_build` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/registry_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` if the builder has already been built, or a
	*   plugin's entry function is still running on it.
	*/
	build() {
		const handle = native.mln_registry_builder_build(this.id);
		return adopt(handle, () => new RegistryHandle(ADOPT, handle), (disposed) => native.mln_registry_dispose(disposed, void 0));
	}
	/**
	* Creates a registry builder.
	*
	* With `includeBuiltins`, the builder starts with the MapLibre Style Spec's
	* built-in layer types, source types, expression functions, and projections;
	* otherwise it starts empty. Load any plugins or register custom source
	* types, and then call `RegistryBuilderHandle.build()`.
	*
	* See `mln_registry_builder_create` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/registry_8h.html).
	*/
	static create(includeBuiltins) {
		const handle = native.mln_registry_builder_create(includeBuiltins);
		return adopt(handle, () => new RegistryBuilderHandle(ADOPT, handle), (disposed) => native.mln_registry_builder_dispose(disposed, void 0));
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_registry_builder_dispose(handle, token));
	}
	/**
	* Loads a compiled plugin module into `builder`.
	*
	* Locates or instantiates the plugin described by `plugin` and runs its entry
	* point synchronously so the plugin can register layer types, expression
	* functions, projections, style members, and target routers against
	* `builder`.
	*
	* See `mln_registry_builder_load_plugin` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/registry_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` if `plugin` is null or malformed, or if the
	*   plugin's registration descriptors are invalid.
	* - `Status.invalidState` if `builder` has already been built, or another
	*   plugin's entry function is still running on it.
	* - `Status.unsupported` if `plugin->kind` is not supported on this platform.
	* - `Status.notFound` if the shared library or entry symbol cannot be found.
	* - `Status.alreadyExists` if a plugin registration collides with an existing
	*   type in `builder`.
	* - `Status.nativeError` if loading, instantiating, or initializing the
	*   plugin fails.
	*/
	loadPlugin(plugin) {
		native.mln_registry_builder_load_plugin(this.id, plugin);
	}
	/**
	* Registers an asynchronous plugin source type on `builder`.
	*
	* Validation and duplicate-name checks run before any process-lifetime state
	* is allocated.
	*
	* See `mln_registry_builder_register_source_type` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/plugin__source_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` if `options` or `handler` is invalid.
	* - `Status.invalidState` if `builder` has already been built, or a plugin's
	*   entry function is still running on it.
	* - `Status.alreadyExists` if a source type with the same name is already
	*   registered on `builder`.
	*/
	registerSourceType(options, handler) {
		return withRegistrations((registrations) => {
			native.mln_registry_builder_register_source_type(this.id, options, handler);
			registrations.commit();
		});
	}
};
defineDisposers(RegistryBuilderHandle, void 0, "dispose");
/**
* A resource load that a resource provider answers.
*
* Disposing of a request without an answer fails it with
* `ResourceErrorReason.other`.
*
* See `mln_resource_request` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var ResourceRequestHandle = class extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "ResourceRequestHandle", { registrations });
	}
	/**
	* Answers a resource request.
	*
	* See `mln_resource_request_complete` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidState` when the library cancelled the request.
	*/
	complete(response) {
		answerSync(this, (handle, token) => native.mln_resource_request_complete(handle, token, response));
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_resource_request_dispose(handle, token));
	}
	/**
	* Reads whether the library cancelled a resource request.
	*
	* See `mln_resource_request_is_cancelled` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	isCancelled() {
		return native.mln_resource_request_is_cancelled(this.id);
	}
	/**
	* Calls a callback when the library cancels a resource request.
	*
	* The callback never runs after the request is answered. A request takes one
	* cancel callback. When the library has already cancelled the request, the
	* call reports that instead and the callback never runs.
	*
	* See `mln_resource_request_set_cancel_callback` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	setCancelCallback(handler) {
		return withRegistrations((registrations) => {
			const result = native.mln_resource_request_set_cancel_callback(this.id, handler);
			if (!result) registrations.commit(rootsOf(this));
			return result;
		});
	}
};
defineDisposers(ResourceRequestHandle, void 0, "dispose");
/**
* A network request that a resource transform answers with its changes.
*
* Disposing of a request without an answer fails it with
* `ResourceErrorReason.other`.
*
* See `mln_resource_transform_request` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var ResourceTransformRequestHandle = class extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "ResourceTransformRequestHandle", { registrations });
	}
	/**
	* Answers a resource transform request with the changes to make to it.
	*
	* A null `response` sends the request as it is.
	*
	* See `mln_resource_transform_request_complete` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	complete(response) {
		answerSync(this, (handle, token) => native.mln_resource_transform_request_complete(handle, token, response));
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_resource_transform_request_dispose(handle, token));
	}
	/**
	* Fails a resource transform request without sending it.
	*
	* The library retries a request that failed for a reason it retries, such as
	* `ResourceErrorReason.connection`, and the retry calls the transform again.
	*
	* See `mln_resource_transform_request_fail` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	fail(error) {
		answerSync(this, (handle, token) => native.mln_resource_transform_request_fail(handle, token, error));
	}
};
defineDisposers(ResourceTransformRequestHandle, void 0, "dispose");
/**
* A runtime owns maps and the network and cache settings that they share.
*
* See `mln_runtime` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var RuntimeHandle = class RuntimeHandle extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "RuntimeHandle", {
			registrations,
			root: true
		});
	}
	/** The commands of this owner that discard their outcomes. */
	get discarding() {
		return new RuntimeHandleDiscarding(ADOPT, this);
	}
	/**
	* Creates a runtime.
	*
	* A runtime holds maps and the resource loading, cache, and offline regions
	* that they share.
	*
	* In a browser, the library runs on the thread that loaded its module and
	* never blocks it: commands, render sessions, completions, wakes and
	* callbacks all run on that thread, in tasks of the library's own after the
	* call that started them returns. Wait for a completion with a callback, or
	* yield to the event loop; a blocking wait can't end. Load the module on a
	* dedicated Web Worker, so that the map's work doesn't delay the page. On the
	* page's thread it works too, but every frame and style parse runs there.
	*
	* See `mln_runtime_create` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when the cache database file that `options`
	*   names can't be opened or created, or when `options->user_agent` isn't a
	*   valid HTTP `User-Agent` header value.
	* - `Status.unsupported` in a browser for a cache path: the browser caches
	*   the runtime's requests.
	*/
	static create(options) {
		const handle = native.mln_runtime_create(options);
		return adopt(handle, () => new RuntimeHandle(ADOPT, handle), (disposed) => native.mln_runtime_dispose(disposed, void 0));
	}
	/**
	* Creates a map on `runtime`.
	*
	* Asynchronous calls on the map before the completion runs wait for it, and
	* complete with `Status.invalidState` when creation fails.
	*
	* See `mln_runtime_create_map` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when the `fallback_font_faces` of `options`
	*   isn't an array of font files.
	*/
	createMap(options) {
		return attach((completion) => native.mln_runtime_create_map(this.id, options, completion), (handle, ready) => adopt(handle, () => new MapHandle(ADOPT, handle, this, ready), (disposed) => native.mln_map_dispose(disposed, void 0)));
	}
	/**
	* Creates an offline region in the runtime's cache file.
	*
	* `metadata` holds any bytes to store with the region, such as its name. The
	* region doesn't download until `RuntimeHandle.updateOfflineRegion()` makes
	* its download active.
	*
	* See `mln_runtime_create_offline_region` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no cache file.
	*/
	createOfflineRegion(definition, metadata) {
		return query((completion) => native.mln_runtime_create_offline_region(this.id, definition, metadata, completion));
	}
	/**
	* Deletes the offline region `regionId` from the runtime's cache file.
	*
	* See `mln_runtime_delete_offline_region` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no cache file.
	* - `Status.notFound` when the cache file has no region `regionId`.
	*/
	deleteOfflineRegion(regionId) {
		return run((completion) => native.mln_runtime_delete_offline_region(this.id, regionId, completion));
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_runtime_dispose(handle, token));
	}
	/**
	* Reads how long the resources of the offline region `regionId` stay usable.
	*
	* See `mln_runtime_get_offline_region_expiry` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no cache file.
	* - `Status.notFound` when the cache file has no region `regionId`.
	*/
	getOfflineRegionExpiry(regionId) {
		return query((completion) => native.mln_runtime_get_offline_region_expiry(this.id, regionId, completion));
	}
	/**
	* Reads the download progress of the offline region `regionId`.
	*
	* While the download is active, the counts cover what it has visited. Once
	* it's inactive, they cover every resource the region holds, including those
	* that only earlier versions of its style listed, so the completed counts can
	* exceed the required counts.
	*
	* See `mln_runtime_get_offline_region_status` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no cache file.
	* - `Status.notFound` when the cache file has no region `regionId`.
	*/
	getOfflineRegionStatus(regionId) {
		return query((completion) => native.mln_runtime_get_offline_region_status(this.id, regionId, completion));
	}
	/**
	* Makes each resource of the offline region `regionId` stale, so maps check
	* it with the server when they next use it.
	*
	* The region keeps its resources, and maps show them while they check them,
	* except those that the server requires checking first. Starting the region's
	* download again checks every resource with the server. If the style or a
	* TileJSON document is then missing or invalid, the download reports an
	* offline region response error and goes on from the stored copy. Resources
	* that the current style no longer lists stay in the region until it's
	* deleted.
	*
	* See `mln_runtime_invalidate_offline_region` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no cache file.
	* - `Status.notFound` when the cache file has no region `regionId`.
	*/
	invalidateOfflineRegion(regionId) {
		return run((completion) => native.mln_runtime_invalidate_offline_region(this.id, regionId, completion));
	}
	/**
	* Lists the offline regions in the runtime's cache file.
	*
	* See `mln_runtime_list_offline_regions` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no cache file.
	*/
	listOfflineRegions() {
		return query((completion) => native.mln_runtime_list_offline_regions(this.id, completion));
	}
	/**
	* Copies the offline regions of another cache file into the runtime's cache
	* file.
	*
	* A region whose definition and metadata match one that the runtime's file
	* already has isn't copied again. The result lists the runtime's copy of each
	* region in the other file.
	*
	* See `mln_runtime_merge_offline_regions` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `sideDatabasePath` isn't a readable
	*   database file.
	* - `Status.unsupported` in a browser, where the runtime has no cache file.
	*/
	mergeOfflineRegions(sideDatabasePath) {
		return query((completion) => native.mln_runtime_merge_offline_regions(this.id, sideDatabasePath, completion));
	}
	/**
	* Releases a runtime.
	*
	* Release the runtime's maps first.
	*
	* See `mln_runtime_release` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	release() {
		return closeAsync(this, (handle, token) => submitRun((completion) => native.mln_runtime_release(handle, token, completion)));
	}
	/**
	* Runs a maintenance action on the runtime's cache database.
	*
	* See `mln_runtime_run_cache_database_operation` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no cache
	*   database.
	*/
	runCacheDatabaseOperation(operation) {
		return run((completion) => native.mln_runtime_run_cache_database_operation(this.id, operation, completion));
	}
	/**
	* Sends the events of the runtime and its maps to a callback.
	*
	* The callback replaces the one set before. A null `handler` stops sending
	* events to a callback.
	*
	* See `mln_runtime_set_event_handler` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	setEventHandler(handler) {
		return withRegistrations((registrations) => command((completion) => {
			native.mln_runtime_set_event_handler(this.id, handler, completion);
			registrations.commit(rootsOf(this));
		}));
	}
	/**
	* Limits the size of the runtime's ambient cache.
	*
	* `size` is in bytes. Offline regions don't count toward it. It defaults to
	* 50 MB, or to 0 in the browser when the runtime has no cache file.
	*
	* See `mln_runtime_set_maximum_ambient_cache_size` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no ambient
	*   cache.
	*/
	setMaximumAmbientCacheSize(size) {
		return run((completion) => native.mln_runtime_set_maximum_ambient_cache_size(this.id, size, completion));
	}
	/**
	* Serves the runtime's network requests through a callback.
	*
	* The provider receives the network requests that its routes match, and the
	* library loads the rest as usual. A provider can serve URL schemes that the
	* library can't load itself. The provider replaces the one set before. A null
	* `provider` removes the provider, so the library loads every request itself.
	*
	* See `mln_runtime_set_resource_provider` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	setResourceProvider(provider) {
		return withRegistrations((registrations) => command((completion) => {
			native.mln_runtime_set_resource_provider(this.id, provider, completion);
			registrations.commit(rootsOf(this));
		}));
	}
	/**
	* Changes the runtime's network requests before the library sends them.
	*
	* The transform can rewrite a request's URL, add HTTP headers to it, or fail
	* it. It replaces the one set before, whose unanswered requests still wait
	* for their answers. A null `transform` stops changing the runtime's network
	* requests.
	*
	* See `mln_runtime_set_resource_transform` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	setResourceTransform(transform) {
		return withRegistrations((registrations) => command((completion) => {
			native.mln_runtime_set_resource_transform(this.id, transform, completion);
			registrations.commit(rootsOf(this));
		}));
	}
	/**
	* Changes the offline region `regionId`, and reads it back.
	*
	* Settings that `update` doesn't set keep their current values.
	*
	* See `mln_runtime_update_offline_region` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/map_8h.html).
	*
	* Errors:
	*
	* - `Status.unsupported` in a browser, where the runtime has no cache file.
	* - `Status.notFound`, changing nothing, when the cache file has no region
	*   `regionId`.
	*/
	updateOfflineRegion(regionId, update) {
		return query((completion) => native.mln_runtime_update_offline_region(this.id, regionId, update, completion));
	}
};
defineDisposers(RuntimeHandle, "release", "dispose");
var _owner2 = /* @__PURE__ */ new WeakMap();
/**
* The commands of a {@link RuntimeHandle} that discard their outcomes:
* each returns once native code accepts it and allocates no completion.
* A later completion on the same map fences them.
*/
var RuntimeHandleDiscarding = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, owner) {
		_classPrivateFieldInitSpec(this, _owner2, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_owner2, this, owner);
	}
	/**
	* Sends the events of the runtime and its maps to a callback.
	*
	* The callback replaces the one set before. A null `handler` stops sending
	* events to a callback.
	*
	* See `mln_runtime_set_event_handler` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	setEventHandler(handler) {
		withRegistrations((registrations) => {
			native.mln_runtime_set_event_handler(_classPrivateFieldGet2(_owner2, this).id, handler, void 0);
			registrations.commit(rootsOf(_classPrivateFieldGet2(_owner2, this)));
		});
	}
	/**
	* Serves the runtime's network requests through a callback.
	*
	* The provider receives the network requests that its routes match, and the
	* library loads the rest as usual. A provider can serve URL schemes that the
	* library can't load itself. The provider replaces the one set before. A null
	* `provider` removes the provider, so the library loads every request itself.
	*
	* See `mln_runtime_set_resource_provider` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	setResourceProvider(provider) {
		withRegistrations((registrations) => {
			native.mln_runtime_set_resource_provider(_classPrivateFieldGet2(_owner2, this).id, provider, void 0);
			registrations.commit(rootsOf(_classPrivateFieldGet2(_owner2, this)));
		});
	}
	/**
	* Changes the runtime's network requests before the library sends them.
	*
	* The transform can rewrite a request's URL, add HTTP headers to it, or fail
	* it. It replaces the one set before, whose unanswered requests still wait
	* for their answers. A null `transform` stops changing the runtime's network
	* requests.
	*
	* See `mln_runtime_set_resource_transform` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/runtime_8h.html).
	*/
	setResourceTransform(transform) {
		withRegistrations((registrations) => {
			native.mln_runtime_set_resource_transform(_classPrivateFieldGet2(_owner2, this).id, transform, void 0);
			registrations.commit(rootsOf(_classPrivateFieldGet2(_owner2, this)));
		});
	}
};
/**
* A parsed style expression.
*
* See `mln_style_expression` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var StyleExpressionHandle = class StyleExpressionHandle extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "StyleExpressionHandle", { registrations });
	}
	/**
	* Parses a style
	* &#91;expression&#93;(https://maplibre.org/maplibre-style-spec/expressions/)
	* to evaluate without a map.
	*
	* See `mln_style_expression_create` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style__expression_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `expression` isn't a valid expression, or
	*   its result can't have the expected type.
	*/
	static create(expression, options) {
		const handle = native.mln_style_expression_create(expression, options);
		return adopt(handle, () => new StyleExpressionHandle(ADOPT, handle), (disposed) => native.mln_style_expression_dispose(disposed, void 0));
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_style_expression_dispose(handle, token));
	}
	/**
	* Evaluates a style expression and writes its result as JSON.
	*
	* A number in the result that isn't finite becomes null. An sRGB color is
	* `["rgba", r, g, b, a]`, with red, green, and blue from 0 to 255 and alpha
	* from 0 to 1, and a wide-gamut color is `["to-color", "color(display-p3
	* …)"]`, each exact only to single precision. Formatted text is a `["format",
	* …]` expression, an image is `{"name": …, "available": …}`, padding is
	* `[top, right, bottom, left]`, and a variable anchor offset is `[anchor, [x,
	* y], …]`.
	*
	* See `mln_style_expression_evaluate` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style__expression_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when the expression fails to evaluate, such as
	*   when it reads an input that `inputs` doesn't set.
	*/
	evaluate(inputs) {
		return native.mln_style_expression_evaluate(this.id, inputs);
	}
	/**
	* Reads what a style expression's result depends on.
	*
	* See `mln_style_expression_get_info` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/style__expression_8h.html).
	*/
	getInfo() {
		return native.mln_style_expression_get_info(this.id);
	}
};
defineDisposers(StyleExpressionHandle, void 0, "dispose");
/**
* A tile fetch request that a plugin source answers.
*
* Disposing of a request without an answer fails the tile load.
*
* See `mln_tile_request` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
*/
var TileRequestHandle = class extends Owner {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle, registrations) {
		super(key, handle, "TileRequestHandle", { registrations });
	}
	/**
	* Answers a plugin source tile request from any thread.
	*
	* See `mln_tile_request_deliver` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/plugin__source_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `response` is null or malformed, when its
	*   payload kind does not match the source's `kind` (for example,
	*   GeoJSON/MVT/MLT for a raster source or encoded image bytes for a geometry
	*   source), when GeoJSON fails to parse, or when encoded image bytes are
	*   empty.
	*/
	deliver(response) {
		answerSync(this, (handle, token) => native.mln_tile_request_deliver(handle, token, response));
	}
	/**
	* Retires a handle of any kind.
	*
	* For orderly teardown of a map or runtime, use its release function and wait
	* for its completion. Use disposal from destructors and finalizers and for
	* handles that have no release function.
	*
	* Disposal accepts a handle in any state. It can wait for work already in
	* flight, such as a map's render call on another thread or a GPU device
	* saving its pipeline cache. A runtime finishes its teardown in the
	* background once its maps are released. A map detaches or abandons any
	* attached target, which ends the frames you hold from it, and finishes in
	* the background. Disposing of `undefined`, or of a handle that was released
	* or disposed of already, does nothing.
	*
	* See `mln_handle_dispose` in the
	* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/base_8h.html).
	*
	* Errors:
	*
	* - `Status.invalidArgument` when `handleValue` isn't one that the library
	*   created.
	*/
	dispose() {
		closeSync(this, (handle, token) => native.mln_tile_request_dispose(handle, token));
	}
};
defineDisposers(TileRequestHandle, void 0, "dispose");
function scopeAcquiredFrameTexture(scope, value) {
	switch (value.kind) {
		case "metal": return {
			kind: "metal",
			value: new ScopedMetalTextureFrame(ADOPT, scope, value.value)
		};
		case "vulkan": return {
			kind: "vulkan",
			value: new ScopedVulkanTextureFrame(ADOPT, scope, value.value)
		};
		case "openGl": return {
			kind: "openGl",
			value: new ScopedOpenGlTextureFrame(ADOPT, scope, value.value)
		};
		case "webGl": return {
			kind: "webGl",
			value: new ScopedWebGlTextureFrame(ADOPT, scope, value.value)
		};
		case "d3d12": return {
			kind: "d3d12",
			value: new ScopedD3d12TextureFrame(ADOPT, scope, value.value)
		};
		case "ioSurface": return {
			kind: "ioSurface",
			value: new ScopedIoSurfaceFrame(ADOPT, scope, value.value)
		};
		case "dmaBuf": return {
			kind: "dmaBuf",
			value: new ScopedDmaBufFrame(ADOPT, scope, value.value)
		};
		case "androidHardwareBuffer": return {
			kind: "androidHardwareBuffer",
			value: new ScopedAndroidHardwareBufferFrame(ADOPT, scope, value.value)
		};
		case "dxgiSharedTexture": return {
			kind: "dxgiSharedTexture",
			value: new ScopedDxgiSharedTextureFrame(ADOPT, scope, value.value)
		};
		case "opaqueFd": return {
			kind: "opaqueFd",
			value: new ScopedOpaqueFdFrame(ADOPT, scope, value.value)
		};
		default: return value;
	}
}
var _value = /* @__PURE__ */ new WeakMap();
var _scope = /* @__PURE__ */ new WeakMap();
/**
* A `AndroidHardwareBufferFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedAndroidHardwareBufferFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value, void 0);
		_classPrivateFieldInitSpec(this, _scope, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value, this, value);
		_classPrivateFieldSet2(_scope, this, scope);
	}
	get buffer() {
		return _classPrivateFieldGet2(_scope, this).active(_classPrivateFieldGet2(_value, this)).buffer;
	}
};
var _value2 = /* @__PURE__ */ new WeakMap();
var _scope2 = /* @__PURE__ */ new WeakMap();
/**
* A `D3d12TextureFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedD3d12TextureFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value2, void 0);
		_classPrivateFieldInitSpec(this, _scope2, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value2, this, value);
		_classPrivateFieldSet2(_scope2, this, scope);
	}
	get resource() {
		return _classPrivateFieldGet2(_scope2, this).active(_classPrivateFieldGet2(_value2, this)).resource;
	}
	get device() {
		return _classPrivateFieldGet2(_scope2, this).active(_classPrivateFieldGet2(_value2, this)).device;
	}
	get format() {
		return _classPrivateFieldGet2(_value2, this).format;
	}
	get state() {
		return _classPrivateFieldGet2(_value2, this).state;
	}
	get depthResource() {
		return _classPrivateFieldGet2(_scope2, this).active(_classPrivateFieldGet2(_value2, this)).depthResource;
	}
	get depthFormat() {
		return _classPrivateFieldGet2(_value2, this).depthFormat;
	}
	get depthState() {
		return _classPrivateFieldGet2(_value2, this).depthState;
	}
};
var _value3 = /* @__PURE__ */ new WeakMap();
var _scope3 = /* @__PURE__ */ new WeakMap();
/**
* A `DmaBufFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedDmaBufFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value3, void 0);
		_classPrivateFieldInitSpec(this, _scope3, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value3, this, value);
		_classPrivateFieldSet2(_scope3, this, scope);
	}
	get fourcc() {
		return _classPrivateFieldGet2(_value3, this).fourcc;
	}
	get modifier() {
		return _classPrivateFieldGet2(_value3, this).modifier;
	}
	get planes() {
		return _classPrivateFieldGet2(_scope3, this).active(_classPrivateFieldGet2(_value3, this)).planes;
	}
};
var _value4 = /* @__PURE__ */ new WeakMap();
var _scope4 = /* @__PURE__ */ new WeakMap();
/**
* A `DxgiSharedTextureFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedDxgiSharedTextureFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value4, void 0);
		_classPrivateFieldInitSpec(this, _scope4, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value4, this, value);
		_classPrivateFieldSet2(_scope4, this, scope);
	}
	get format() {
		return _classPrivateFieldGet2(_value4, this).format;
	}
	get handle() {
		return _classPrivateFieldGet2(_scope4, this).active(_classPrivateFieldGet2(_value4, this)).handle;
	}
};
var _value5 = /* @__PURE__ */ new WeakMap();
var _scope5 = /* @__PURE__ */ new WeakMap();
/**
* A `GpuSync` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withProducerSync} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedGpuSync = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value5, void 0);
		_classPrivateFieldInitSpec(this, _scope5, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value5, this, value);
		_classPrivateFieldSet2(_scope5, this, scope);
	}
	get kind() {
		return _classPrivateFieldGet2(_value5, this).kind;
	}
	get handle() {
		return _classPrivateFieldGet2(_scope5, this).active(_classPrivateFieldGet2(_value5, this)).handle;
	}
	get value() {
		return _classPrivateFieldGet2(_value5, this).value;
	}
};
var _value6 = /* @__PURE__ */ new WeakMap();
var _scope6 = /* @__PURE__ */ new WeakMap();
/**
* A `IoSurfaceFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedIoSurfaceFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value6, void 0);
		_classPrivateFieldInitSpec(this, _scope6, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value6, this, value);
		_classPrivateFieldSet2(_scope6, this, scope);
	}
	get surface() {
		return _classPrivateFieldGet2(_scope6, this).active(_classPrivateFieldGet2(_value6, this)).surface;
	}
};
var _value7 = /* @__PURE__ */ new WeakMap();
var _scope7 = /* @__PURE__ */ new WeakMap();
/**
* A `MetalTextureFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedMetalTextureFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value7, void 0);
		_classPrivateFieldInitSpec(this, _scope7, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value7, this, value);
		_classPrivateFieldSet2(_scope7, this, scope);
	}
	get texture() {
		return _classPrivateFieldGet2(_scope7, this).active(_classPrivateFieldGet2(_value7, this)).texture;
	}
	get device() {
		return _classPrivateFieldGet2(_scope7, this).active(_classPrivateFieldGet2(_value7, this)).device;
	}
	get pixelFormat() {
		return _classPrivateFieldGet2(_value7, this).pixelFormat;
	}
	get depthTexture() {
		return _classPrivateFieldGet2(_scope7, this).active(_classPrivateFieldGet2(_value7, this)).depthTexture;
	}
	get depthPixelFormat() {
		return _classPrivateFieldGet2(_value7, this).depthPixelFormat;
	}
};
var _value8 = /* @__PURE__ */ new WeakMap();
var _scope8 = /* @__PURE__ */ new WeakMap();
/**
* A `OpaqueFdFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedOpaqueFdFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value8, void 0);
		_classPrivateFieldInitSpec(this, _scope8, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value8, this, value);
		_classPrivateFieldSet2(_scope8, this, scope);
	}
	get fd() {
		return _classPrivateFieldGet2(_scope8, this).active(_classPrivateFieldGet2(_value8, this)).fd;
	}
	get allocationSize() {
		return _classPrivateFieldGet2(_value8, this).allocationSize;
	}
	get dedicated() {
		return _classPrivateFieldGet2(_value8, this).dedicated;
	}
	get format() {
		return _classPrivateFieldGet2(_value8, this).format;
	}
	get depthFd() {
		return _classPrivateFieldGet2(_scope8, this).active(_classPrivateFieldGet2(_value8, this)).depthFd;
	}
	get depthAllocationSize() {
		return _classPrivateFieldGet2(_value8, this).depthAllocationSize;
	}
	get depthDedicated() {
		return _classPrivateFieldGet2(_value8, this).depthDedicated;
	}
	get depthFormat() {
		return _classPrivateFieldGet2(_value8, this).depthFormat;
	}
};
var _value9 = /* @__PURE__ */ new WeakMap();
var _scope9 = /* @__PURE__ */ new WeakMap();
/**
* A `OpenGlTextureFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedOpenGlTextureFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value9, void 0);
		_classPrivateFieldInitSpec(this, _scope9, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value9, this, value);
		_classPrivateFieldSet2(_scope9, this, scope);
	}
	get texture() {
		return _classPrivateFieldGet2(_scope9, this).active(_classPrivateFieldGet2(_value9, this)).texture;
	}
	get target() {
		return _classPrivateFieldGet2(_value9, this).target;
	}
	get depthTexture() {
		return _classPrivateFieldGet2(_scope9, this).active(_classPrivateFieldGet2(_value9, this)).depthTexture;
	}
	get depthInternalFormat() {
		return _classPrivateFieldGet2(_value9, this).depthInternalFormat;
	}
};
var _value10 = /* @__PURE__ */ new WeakMap();
var _scope10 = /* @__PURE__ */ new WeakMap();
/**
* A `VulkanTextureFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedVulkanTextureFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value10, void 0);
		_classPrivateFieldInitSpec(this, _scope10, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value10, this, value);
		_classPrivateFieldSet2(_scope10, this, scope);
	}
	get image() {
		return _classPrivateFieldGet2(_scope10, this).active(_classPrivateFieldGet2(_value10, this)).image;
	}
	get imageView() {
		return _classPrivateFieldGet2(_scope10, this).active(_classPrivateFieldGet2(_value10, this)).imageView;
	}
	get device() {
		return _classPrivateFieldGet2(_scope10, this).active(_classPrivateFieldGet2(_value10, this)).device;
	}
	get format() {
		return _classPrivateFieldGet2(_value10, this).format;
	}
	get layout() {
		return _classPrivateFieldGet2(_value10, this).layout;
	}
	get depthImage() {
		return _classPrivateFieldGet2(_scope10, this).active(_classPrivateFieldGet2(_value10, this)).depthImage;
	}
	get depthImageView() {
		return _classPrivateFieldGet2(_scope10, this).active(_classPrivateFieldGet2(_value10, this)).depthImageView;
	}
	get depthFormat() {
		return _classPrivateFieldGet2(_value10, this).depthFormat;
	}
	get depthLayout() {
		return _classPrivateFieldGet2(_value10, this).depthLayout;
	}
};
var _value11 = /* @__PURE__ */ new WeakMap();
var _scope11 = /* @__PURE__ */ new WeakMap();
/**
* A `WebGlTextureFrame` whose native objects stay valid only while the
* callback of {@link AcquiredFrameHandle.withTexture} runs. Its other members stay
* readable after the callback returns.
*/
var ScopedWebGlTextureFrame = class {
	/**
	* Created by the API, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, scope, value) {
		_classPrivateFieldInitSpec(this, _value11, void 0);
		_classPrivateFieldInitSpec(this, _scope11, void 0);
		checkKey(key);
		_classPrivateFieldSet2(_value11, this, value);
		_classPrivateFieldSet2(_scope11, this, scope);
	}
	get texture() {
		return _classPrivateFieldGet2(_scope11, this).active(_classPrivateFieldGet2(_value11, this)).texture;
	}
	get target() {
		return _classPrivateFieldGet2(_value11, this).target;
	}
	get depthTexture() {
		return _classPrivateFieldGet2(_scope11, this).active(_classPrivateFieldGet2(_value11, this)).depthTexture;
	}
};
defineCallbacks([
	(target, args) => {
		const callback = target.callback;
		const [end] = args;
		callback(end);
	},
	(target, args) => {
		const callback = target.callback;
		const [severity, event, code, message] = args;
		callback(severity, event, code, message);
	},
	(target, args) => {
		const callback = target.cancelTile;
		const [info] = args;
		callback(info);
	},
	(target, args) => {
		const [info, request] = args;
		const owner = adopt(request, () => new TileRequestHandle(ADOPT, request), (disposed) => native.mln_tile_request_dispose(disposed, void 0));
		try {
			(0, target.fetchTile)(info, owner);
		} catch (error) {
			owner.dispose();
			throw error;
		}
	},
	(target, args) => {
		const [request, handleValue] = args;
		const owner = adopt(handleValue, () => new ResourceRequestHandle(ADOPT, handleValue), (disposed) => native.mln_resource_request_dispose(disposed, void 0));
		try {
			(0, target.callback)(request, owner);
		} catch (error) {
			owner.dispose();
			throw error;
		}
	},
	(target, _args) => {
		(0, target.callback)();
	},
	(target, args) => {
		const [kind, url, request] = args;
		const owner = adopt(request, () => new ResourceTransformRequestHandle(ADOPT, request), (disposed) => native.mln_resource_transform_request_dispose(disposed, void 0));
		try {
			(0, target.callback)(kind, url, owner);
		} catch (error) {
			owner.dispose();
			throw error;
		}
	},
	(target, args) => {
		const callback = target.callback;
		const [events] = args;
		callback(events);
	},
	(target, _args) => {
		(0, target.callback)();
	}
]);
// src/internal/wakes.ts
var _latched = /* @__PURE__ */ new WeakMap();
var _waiters = /* @__PURE__ */ new WeakMap();
/**
* Turns a wake callback into Promises.
*
* Pass {@link AwaitableWake.wake} as the callback of any wake, such as a
* render session's frame wake, or call it from a callback, such as a runtime's
* event handler. {@link AwaitableWake.next} resolves at the next wake. A wake
* that arrives while nothing waits is kept for the next call. A pending wait
* holds the event loop open, but the wake callback alone doesn't. A resolved
* wait means the receiver has work, which the caller then drains.
*/
var AwaitableWake = class {
	constructor() {
		_classPrivateFieldInitSpec(this, _latched, false);
		_classPrivateFieldInitSpec(this, _waiters, /* @__PURE__ */ new Set());
		_defineProperty(this, "wake", () => {
			if (_classPrivateFieldGet2(_waiters, this).size === 0) {
				_classPrivateFieldSet2(_latched, this, true);
				return;
			}
			const waiters = [..._classPrivateFieldGet2(_waiters, this)];
			_classPrivateFieldGet2(_waiters, this).clear();
			for (const waiter of waiters) {
				waiter.cleanup();
				waiter.resolve();
			}
		});
	}
	/** Resolves at the next wake after the previous wait resolved. */
	next(options = {}) {
		const { signal } = options;
		if (signal?.aborted) return Promise.reject(signal.reason);
		if (_classPrivateFieldGet2(_latched, this)) {
			_classPrivateFieldSet2(_latched, this, false);
			return Promise.resolve();
		}
		return new Promise((resolve, reject) => {
			const abort = () => {
				_classPrivateFieldGet2(_waiters, this).delete(waiter);
				waiter.cleanup();
				reject(signal.reason);
			};
			let held = true;
			const waiter = {
				resolve,
				reject,
				cleanup: () => {
					signal?.removeEventListener("abort", abort);
					if (held) {
						held = false;
						unhold();
					}
				}
			};
			hold();
			_classPrivateFieldGet2(_waiters, this).add(waiter);
			signal?.addEventListener("abort", abort, { once: true });
		});
	}
};
export { CameraUpdateMode as $, ResourceUsage as $t, initAndroid as A, OpenGlContextProviderFlag as At, bindAddon as B, RenderCapabilityFlag as Bt, ScopedWebGlTextureFrame as C, MapLoadError as Ct, gestureResolveOptions as D, NorthOrientation as Dt, cVersion as E, NetworkStatus as Et, webFree as F, Pole as Ft, CAMERA_AXIS_NOTCH_CAPACITY as G, RenderTargetKindFlag as Gt, AbiVersionMismatchError as H, RenderMode as Ht, webObjectRelease as I, QueueLock as It, CameraChangeMode as J, ResourceKindFlag as Jt, CacheDatabaseOperation as K, ResourceErrorReason as Kt, ADOPT as L, RenderAbandonDisposition as Lt, setLogCallback as M, PaddingKeep as Mt, setNetworkMode as N, PluginTileNecessity as Nt, getLibraryCapabilities as O, OfflineRegionDownloadState as Ot, webAlloc as P, PointerKind as Pt, CameraTransitionOutcome as Q, ResourceStoragePolicy as Qt, checkKey as R, RenderBackend as Rt, ScopedVulkanTextureFrame as S, LogSeverityFlag as St, TileRequestHandle as T, NetworkMode as Tt, MaplibreError as U, RenderResult as Ut, native as V, RenderDriverKind as Vt, AcquiredFrameTextureKind as W, RenderState as Wt, CameraChangeSource as X, ResourcePriority as Xt, CameraChangePartFlag as Y, ResourceLoadingMethod as Yt, CameraNotchSource as Z, ResourceResponseStatus as Zt, ScopedGpuSync as _, _classPrivateFieldGet2 as _n, GpuPowerPreference as _t, MapHandle as a, StyleImageTextFit as an, FRAME_DEMAND_TOKEN_PACED as at, ScopedOpaqueFdFrame as b, LogEvent as bt, RegistryHandle as c, StyleTileScheme as cn, GESTURE_RESULT_EVENT_CAPACITY as ct, RuntimeHandle as d, TileOperation as dn, GestureMode as dt, RuntimeEventFlag as en, ClipDepthRange as et, RuntimeHandleDiscarding as f, VULKAN_NON_DISPATCHABLE_HANDLE_NULL as fn, GestureNextTick as ft, ScopedDxgiSharedTextureFrame as g, cameraToOptions as gn, GpuExportKindFlag as gt, ScopedDmaBufFrame as h, Wake as hn, GpuExportKind as ht, GpuDeviceHandle as i, StyleExpressionTypeKind as in, DepthStencilFormatFlag as it, setLogAsyncSeverityMask as j, PROJECTION_NAME_CAPACITY as jt, getNetworkState as k, OpenGlClientApi as kt, ResourceRequestHandle as l, TEXTURE_RING_MAX_DEPTH as ln, GestureAnchor as lt, ScopedD3d12TextureFrame as m, VulkanImageOwner as mn, GlobePanMode as mt, AcquiredFrameHandle as n, RuntimeEventType as nn, D3d12CompositionKind as nt, MapHandleDiscarding as o, StyleLayerVisibility as on, FRAME_DEMAND_TOKEN_STILL_IMAGE as ot, ScopedAndroidHardwareBufferFrame as p, ViewLocationInfoField as pn, GesturePointerFlag as pt, CameraAxis as q, ResourceKind as qt, GestureRecognizerHandle as r, Status as rn, DIAGNOSTIC_MESSAGE_CAPACITY as rt, RegistryBuilderHandle as s, StyleRasterDemEncoding as sn, FrameDemandFlag as st, AwaitableWake as t, RuntimeEventSourceType as tn, ConstrainMode as tt, ResourceTransformRequestHandle as u, TerrainSkirtLength as un, GestureDragAction as ut, ScopedIoSurfaceFrame as v, _classPrivateFieldSet2 as vn, GpuSyncKind as vt, StyleExpressionHandle as w, MapMode as wt, ScopedOpenGlTextureFrame as x, LogSeverity as xt, ScopedMetalTextureFrame as y, _classPrivateFieldInitSpec as yn, GpuSyncKindFlag as yt, installRealm as z, RenderBackendFlag as zt };
