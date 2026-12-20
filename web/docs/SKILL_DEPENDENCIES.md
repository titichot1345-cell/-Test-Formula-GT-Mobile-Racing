# Dependencies

ไม่มี dependency ระหว่าง skill เกมที่ยืนยันได้ ใช้เครื่องมือในโปรเจกต์โดยตรง npm ci → Node tests และ TypeScript → Vite → Playwright + Chromium ส่วน Blender → GLB → Three.js เป็นงานถัดไป ห้ามรวม import map CDN กับ npm ใน build เดียวกัน และห้ามให้ Rapier กับ loop เดิมขยับรถซ้ำ
