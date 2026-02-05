const fs = require('fs');
const path = require('path');

const resourceName = GetCurrentResourceName();
const resourcePath = GetResourcePath(resourceName);

setTimeout(() => {
    const imagesDir = path.join(resourcePath, 'images');
    if (!fs.existsSync(imagesDir)) {
        fs.mkdirSync(imagesDir, { recursive: true });
    }
    console.log('[meteo-vehiclecapture] Ready - Images saved to: ' + imagesDir);
}, 100);

RegisterNetEvent('meteo-vehiclecapture:saveImage');
on('meteo-vehiclecapture:saveImage', (imageData, filename) => {
    const src = global.source;

    if (!imageData) return;

    let base64Data = imageData;
    const match = imageData.match(/base64,(.+)/);
    if (match) {
        base64Data = match[1];
    }

    const buffer = Buffer.from(base64Data, 'base64');
    const filePath = path.join(resourcePath, 'images', filename);

    try {
        fs.writeFileSync(filePath, buffer);
        console.log('[meteo-vehiclecapture] Saved: ' + filename);
        emitNet('meteo-vehiclecapture:imageSaved', src, true, filename);
    } catch (err) {
        console.log('[meteo-vehiclecapture] Failed: ' + err.message);
        emitNet('meteo-vehiclecapture:imageSaved', src, false, filename);
    }
});