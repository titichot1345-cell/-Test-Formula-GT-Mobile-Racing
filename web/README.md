# Formula GT • Phase 01

ฐานเว็บ Spa จาก fix/web-spa-trial ที่ 7a569eec5db2083b5b4cfb38dd0af3b26c5f09c0 แยกจากโปรเจกต์ Godot ที่ราก repo ใช้ Node 24 และ npm ใน web/

```sh
npm ci --no-audit --no-fund
npm run check
npm run dev
```

หยุด dev ด้วย Ctrl+C แล้วใช้ npm run preview เพื่อลอง dist/ โดยตรง การติดตั้งครั้งแรกต้องเข้าถึง npm ตั้ง CHROMIUM เป็นพาธเต็มของ Chromium ที่ติดตั้งไว้ก่อนทดสอบเบราว์เซอร์

```sh
export CHROMIUM=/usr/bin/chromium
npm run test:browser
npm run test:dist
```

test:browser ตรวจหน้าเกมและเสียงจากต้นฉบับ ส่วน test:dist ต้อง build ก่อน เปิดเกมที่ /race/ ปิดการเรียกออกนอกพาธและลองเร่งรถทั้ง CPU และ WebGL2 ตั้ง SHOTS เป็นโฟลเดอร์ที่มีอยู่เพื่อเก็บภาพทั้งสองโหมด

- [สถาปัตยกรรมและแผน](docs/ARCHITECTURE.md)
- [ผลตรวจและเงื่อนไขส่งต่อ](docs/QA.md)
- [ทะเบียนเครื่องมือ](docs/SKILL_REGISTRY.md)
- [หลักฐานการค้นคว้า](docs/RESEARCH_MASTER_INDEX.md)

ยังไม่เผยแพร่ dist/ ไป gh-pages และไม่ต้อง commit node_modules หรือ dist ตัวเกมเดิมยังรองรับ static hosting โดยใช้ CDN สำหรับ Three.js ส่วนรถ HD โหลดจากภายนอกเมื่อเลือกเท่านั้น
