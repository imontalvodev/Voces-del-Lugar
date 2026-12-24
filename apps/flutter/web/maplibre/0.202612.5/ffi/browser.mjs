import { $ as CameraUpdateMode, $t as ResourceUsage, A as initAndroid, At as OpenGlContextProviderFlag, B as bindAddon, Bt as RenderCapabilityFlag, C as ScopedWebGlTextureFrame, Ct as MapLoadError, D as gestureResolveOptions, Dt as NorthOrientation, E as cVersion, Et as NetworkStatus, F as webFree, Ft as Pole, G as CAMERA_AXIS_NOTCH_CAPACITY, Gt as RenderTargetKindFlag, H as AbiVersionMismatchError, Ht as RenderMode, I as webObjectRelease, It as QueueLock, J as CameraChangeMode, Jt as ResourceKindFlag, K as CacheDatabaseOperation, Kt as ResourceErrorReason, L as ADOPT, Lt as RenderAbandonDisposition, M as setLogCallback, Mt as PaddingKeep, N as setNetworkMode, Nt as PluginTileNecessity, O as getLibraryCapabilities, Ot as OfflineRegionDownloadState, P as webAlloc, Pt as PointerKind, Q as CameraTransitionOutcome, Qt as ResourceStoragePolicy, R as checkKey, Rt as RenderBackend, S as ScopedVulkanTextureFrame, St as LogSeverityFlag, T as TileRequestHandle, Tt as NetworkMode, U as MaplibreError, Ut as RenderResult, V as native, Vt as RenderDriverKind, W as AcquiredFrameTextureKind, Wt as RenderState, X as CameraChangeSource, Xt as ResourcePriority, Y as CameraChangePartFlag, Yt as ResourceLoadingMethod, Z as CameraNotchSource, Zt as ResourceResponseStatus, _ as ScopedGpuSync, _n as _classPrivateFieldGet2, _t as GpuPowerPreference, a as MapHandle, an as StyleImageTextFit, at as FRAME_DEMAND_TOKEN_PACED, b as ScopedOpaqueFdFrame, bt as LogEvent, c as RegistryHandle, cn as StyleTileScheme, ct as GESTURE_RESULT_EVENT_CAPACITY, d as RuntimeHandle, dn as TileOperation, dt as GestureMode, en as RuntimeEventFlag, et as ClipDepthRange, f as RuntimeHandleDiscarding, fn as VULKAN_NON_DISPATCHABLE_HANDLE_NULL, ft as GestureNextTick, g as ScopedDxgiSharedTextureFrame, gn as cameraToOptions, gt as GpuExportKindFlag, h as ScopedDmaBufFrame, hn as Wake, ht as GpuExportKind, i as GpuDeviceHandle, in as StyleExpressionTypeKind, it as DepthStencilFormatFlag, j as setLogAsyncSeverityMask, jt as PROJECTION_NAME_CAPACITY, k as getNetworkState, kt as OpenGlClientApi, l as ResourceRequestHandle, ln as TEXTURE_RING_MAX_DEPTH, lt as GestureAnchor, m as ScopedD3d12TextureFrame, mn as VulkanImageOwner, mt as GlobePanMode, n as AcquiredFrameHandle, nn as RuntimeEventType, nt as D3d12CompositionKind, o as MapHandleDiscarding, on as StyleLayerVisibility, ot as FRAME_DEMAND_TOKEN_STILL_IMAGE, p as ScopedAndroidHardwareBufferFrame, pn as ViewLocationInfoField, pt as GesturePointerFlag, q as CameraAxis, qt as ResourceKind, r as GestureRecognizerHandle, rn as Status, rt as DIAGNOSTIC_MESSAGE_CAPACITY, s as RegistryBuilderHandle, sn as StyleRasterDemEncoding, st as FrameDemandFlag, t as AwaitableWake, tn as RuntimeEventSourceType, tt as ConstrainMode, u as ResourceTransformRequestHandle, un as TerrainSkirtLength, ut as GestureDragAction, v as ScopedIoSurfaceFrame, vn as _classPrivateFieldSet2, vt as GpuSyncKind, w as StyleExpressionHandle, wt as MapMode, x as ScopedOpenGlTextureFrame, xt as LogSeverity, y as ScopedMetalTextureFrame, yn as _classPrivateFieldInitSpec, yt as GpuSyncKindFlag, z as installRealm, zt as RenderBackendFlag } from "./wakes-CzpCYstn.mjs";
// src/internal/web_objects.ts
let table;
function installWebObjects(loaded) {
	table = loaded;
}
function loaded() {
	if (table === void 0) throw new Error("the MapLibre Native browser module is not loaded; call loadModule() first");
	return table;
}
var _handle = /* @__PURE__ */ new WeakMap();
var _closed = /* @__PURE__ */ new WeakMap();
/**
* A JavaScript object that you lend the browser module, as the handle that a
* descriptor's `mln_web_object` field takes.
*
* A call that takes a handle keeps its own reference to the object, so you may
* close the handle right after the call. A handle is valid only in the module
* that made it.
*
* See `web.h` in the
* [C API reference](https://maplibre.org/maplibre-native-ffi/reference/c/web_8h.html).
*/
var WebObject = class WebObject {
	/**
	* Created by {@link WebObject.of}, which passes a key that only it holds.
	*
	* @internal
	*/
	constructor(key, handle) {
		_classPrivateFieldInitSpec(this, _handle, void 0);
		_classPrivateFieldInitSpec(this, _closed, false);
		checkKey(key);
		_classPrivateFieldSet2(_handle, this, handle);
	}
	/** Lends `value` to the module. */
	static of(value) {
		return new WebObject(ADOPT, loaded().insert(value));
	}
	/**
	* The object that `handle` names, such as the `GPUTexture` of an acquired
	* frame, or undefined for a handle that names none.
	*/
	static get(handle) {
		return loaded().get(handle >>> 0);
	}
	/** The handle, for a descriptor. Throws after close. */
	get handle() {
		if (_classPrivateFieldGet2(_closed, this)) throw new Error("WebObject is closed");
		return _classPrivateFieldGet2(_handle, this);
	}
	/** Releases the module's reference to the object. A second call does nothing. */
	close() {
		if (_classPrivateFieldGet2(_closed, this)) return;
		_classPrivateFieldSet2(_closed, this, true);
		native.mln_web_object_release(_classPrivateFieldGet2(_handle, this));
	}
};
const dispose = Symbol.dispose;
if (dispose !== void 0) Object.defineProperty(WebObject.prototype, dispose, {
	configurable: true,
	writable: true,
	value() {
		this.close();
	}
});
// src/internal/browser_module.ts
let loading;
/**
* Loads the browser module from the URL of its package's
* `maplibre_native_ffi.js`, with the rest of the package beside it.
*
* The module runs on the thread that loads it, and never blocks it: load it
* on a dedicated Web Worker to keep the map's work off the page, and await
* what it reports. It starts its tile workers' Web Workers and loads its
* font-face shaper from files of its package.
*
* Later calls return the first call's Promise. After a failure, the next call
* loads again.
*/
function loadModule(url) {
	loading ??= load(String(url)).catch((error) => {
		loading = void 0;
		throw error;
	});
	return loading;
}
async function load(specifier) {
	const url = new URL(specifier, import.meta.url).href;
	const bindings = await import(
		/* @vite-ignore */
		/* webpackIgnore: true */
		url
);
	await bindings.default();
	const shaper = new URL("mln_web_shaper.js", url).href;
	bindings.mlnWebSetShaperLoader(async () => {
		const module = await import(
			/* @vite-ignore */
			/* webpackIgnore: true */
			shaper
);
		await module.default();
		return module;
	});
	bindAddon(bindings.mlnTsAddon(), {}, installRealm);
	installWebObjects({
		insert: bindings.mlnWebObjectInsert,
		get: bindings.mlnWebObjectGet
	});
}
export { AbiVersionMismatchError, AcquiredFrameHandle, AcquiredFrameTextureKind, AwaitableWake, CAMERA_AXIS_NOTCH_CAPACITY, CacheDatabaseOperation, CameraAxis, CameraChangeMode, CameraChangePartFlag, CameraChangeSource, CameraNotchSource, CameraTransitionOutcome, CameraUpdateMode, ClipDepthRange, ConstrainMode, D3d12CompositionKind, DIAGNOSTIC_MESSAGE_CAPACITY, DepthStencilFormatFlag, FRAME_DEMAND_TOKEN_PACED, FRAME_DEMAND_TOKEN_STILL_IMAGE, FrameDemandFlag, GESTURE_RESULT_EVENT_CAPACITY, GestureAnchor, GestureDragAction, GestureMode, GestureNextTick, GesturePointerFlag, GestureRecognizerHandle, GlobePanMode, GpuDeviceHandle, GpuExportKind, GpuExportKindFlag, GpuPowerPreference, GpuSyncKind, GpuSyncKindFlag, LogEvent, LogSeverity, LogSeverityFlag, MapHandle, MapHandleDiscarding, MapLoadError, MapMode, MaplibreError, NetworkMode, NetworkStatus, NorthOrientation, OfflineRegionDownloadState, OpenGlClientApi, OpenGlContextProviderFlag, PROJECTION_NAME_CAPACITY, PaddingKeep, PluginTileNecessity, PointerKind, Pole, QueueLock, RegistryBuilderHandle, RegistryHandle, RenderAbandonDisposition, RenderBackend, RenderBackendFlag, RenderCapabilityFlag, RenderDriverKind, RenderMode, RenderResult, RenderState, RenderTargetKindFlag, ResourceErrorReason, ResourceKind, ResourceKindFlag, ResourceLoadingMethod, ResourcePriority, ResourceRequestHandle, ResourceResponseStatus, ResourceStoragePolicy, ResourceTransformRequestHandle, ResourceUsage, RuntimeEventFlag, RuntimeEventSourceType, RuntimeEventType, RuntimeHandle, RuntimeHandleDiscarding, ScopedAndroidHardwareBufferFrame, ScopedD3d12TextureFrame, ScopedDmaBufFrame, ScopedDxgiSharedTextureFrame, ScopedGpuSync, ScopedIoSurfaceFrame, ScopedMetalTextureFrame, ScopedOpaqueFdFrame, ScopedOpenGlTextureFrame, ScopedVulkanTextureFrame, ScopedWebGlTextureFrame, Status, StyleExpressionHandle, StyleExpressionTypeKind, StyleImageTextFit, StyleLayerVisibility, StyleRasterDemEncoding, StyleTileScheme, TEXTURE_RING_MAX_DEPTH, TerrainSkirtLength, TileOperation, TileRequestHandle, VULKAN_NON_DISPATCHABLE_HANDLE_NULL, ViewLocationInfoField, VulkanImageOwner, Wake, WebObject, cVersion, cameraToOptions, gestureResolveOptions, getLibraryCapabilities, getNetworkState, initAndroid, loadModule, setLogAsyncSeverityMask, setLogCallback, setNetworkMode, webAlloc, webFree, webObjectRelease };
