import { defineConfig } from "vite";

// Tauri attend un port fixe en dev et des fichiers statiques dans dist/.
export default defineConfig({
  root: "ui",
  clearScreen: false,
  server: { port: 1420, strictPort: true },
  build: { outDir: "../dist", emptyOutDir: true, target: "es2022" },
});
