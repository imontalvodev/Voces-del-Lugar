
const PROBE = "iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAYAAACp8Z5+AAAAT0lEQVR42gFEALv/AAswVXqfxOkOM1h9osfsETYAW4Clyu8UOV6DqM3yFzxhhgCr0PUaP2SJrtP4HUJnjLHWAPsgRWqPtNn+I0htkrfcASYmMCAhKZAw6QAAAABJRU5ErkJggg==";
let exact;
async function read(bitmap) {
  const frame = new VideoFrame(bitmap, { timestamp: 0 });
  try {
    const { width, height } = bitmap;
    const format = frame.format ?? "";
    const bgr = format.startsWith("BGR");
    if (!bgr && !format.startsWith("RGB")) throw new Error(`frame format ${format}`);
    const data = new Uint8Array(width * height * 4);
    await frame.copyTo(data, { layout: [{ offset: 0, stride: width * 4 }] });
    const opaque = format.endsWith("X");
    if (bgr || opaque) {
      for (let i = 0; i < data.length; i += 4) {
        if (bgr) [data[i], data[i + 2]] = [data[i + 2], data[i]];
        if (opaque) data[i + 3] = 255;
      }
    }
    return data;
  } finally {
    frame.close();
  }
}
export async function readFrame(bitmap) {
  exact ??= createImageBitmap(new Blob([Uint8Array.from(atob(PROBE), (c) => c.charCodeAt(0))]),
    { premultiplyAlpha: "none", colorSpaceConversion: "none" })
    .then((probe) => read(probe).finally(() => probe.close()))
    .then((data) => data.every((v, i) => v === (11 + 37 * i) % 256), () => false);
  return (await exact) ? read(bitmap).catch(() => undefined) : undefined;
}
