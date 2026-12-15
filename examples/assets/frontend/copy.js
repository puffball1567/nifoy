export async function copyColor(hex) {
  try {
    await navigator.clipboard.writeText(hex)
  } catch {
    window.prompt("Copy this color", hex)
  }
}
