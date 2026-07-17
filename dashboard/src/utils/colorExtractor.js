// Utility for client-side image color extraction

// Convert RGB to HEX
export const rgbToHex = (r, g, b) => {
  return "#" + [r, g, b].map(x => {
    const hex = x.toString(16);
    return hex.length === 1 ? '0' + hex : hex;
  }).join('').toUpperCase();
};

// Convert RGB to HSL
export const rgbToHsl = (r, g, b) => {
  r /= 255; g /= 255; b /= 255;
  const max = Math.max(r, g, b), min = Math.min(r, g, b);
  let h, s, l = (max + min) / 2;

  if (max === min) {
    h = s = 0; // achromatic
  } else {
    const d = max - min;
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    switch (max) {
      case r: h = (g - b) / d + (g < b ? 6 : 0); break;
      case g: h = (b - r) / d + 2; break;
      case b: h = (r - g) / d + 4; break;
    }
    h /= 6;
  }
  return [h, s, l];
};

// Convert HSL to RGB
export const hslToRgb = (h, s, l) => {
  let r, g, b;

  if (s === 0) {
    r = g = b = l; // achromatic
  } else {
    const hue2rgb = (p, q, t) => {
      if (t < 0) t += 1;
      if (t > 1) t -= 1;
      if (t < 1/6) return p + (q - p) * 6 * t;
      if (t < 1/2) return q;
      if (t < 2/3) return p + (q - p) * (2/3 - t) * 6;
      return p;
    };

    const q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    const p = 2 * l - q;
    r = hue2rgb(p, q, h + 1/3);
    g = hue2rgb(p, q, h);
    b = hue2rgb(p, q, h - 1/3);
  }

  return [Math.round(r * 255), Math.round(g * 255), Math.round(b * 255)];
};

// Calculate luminance (0 to 1)
export const getLuminance = (r, g, b) => {
  const [rs, gs, bs] = [r, g, b].map(c => {
    c = c / 255;
    return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  });
  return 0.2126 * rs + 0.7152 * gs + 0.0722 * bs;
};

// Distance between two RGB colors (Euclidean)
const colorDistance = (c1, c2) => {
  return Math.sqrt(
    Math.pow(c1[0] - c2[0], 2) +
    Math.pow(c1[1] - c2[1], 2) +
    Math.pow(c1[2] - c2[2], 2)
  );
};

/**
 * Extracts a suggested color palette from an image URL or Blob
 * @param {string} imageUrl URL of the image
 * @returns {Promise<{primary: string, secondary: string, background: string, foreground: string, confidence: 'high'|'low'}>}
 */
export const extractColorsFromImage = (imageUrl) => {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.crossOrigin = "Anonymous"; // crucial for CORS if loading from storage
    
    img.onload = () => {
      try {
        const canvas = document.createElement("canvas");
        const ctx = canvas.getContext("2d", { willReadFrequently: true });
        
        // Downscale for performance
        const maxSize = 100;
        let width = img.width;
        let height = img.height;
        
        if (width > maxSize || height > maxSize) {
          if (width > height) {
            height = Math.round((height * maxSize) / width);
            width = maxSize;
          } else {
            width = Math.round((width * maxSize) / height);
            height = maxSize;
          }
        }
        
        canvas.width = width;
        canvas.height = height;
        ctx.drawImage(img, 0, 0, width, height);
        
        const imageData = ctx.getImageData(0, 0, width, height);
        const data = imageData.data;
        
        const buckets = [];
        const distanceThreshold = 35; // How close colors need to be to group together
        
        // Scan pixels
        for (let i = 0; i < data.length; i += 4) {
          const r = data[i];
          const g = data[i + 1];
          const b = data[i + 2];
          const a = data[i + 3];
          
          // Skip highly transparent pixels
          if (a < 50) continue;
          
          // Skip near white
          if (r > 245 && g > 245 && b > 245) continue;
          
          // Skip near black (unless it's the only color, but we'll filter here and rely on fallback if nothing found)
          if (r < 15 && g < 15 && b < 15) continue;

          let found = false;
          for (const bucket of buckets) {
            if (colorDistance(bucket.rgb, [r, g, b]) < distanceThreshold) {
              // Accumulate for average
              bucket.rSum += r;
              bucket.gSum += g;
              bucket.bSum += b;
              bucket.count++;
              found = true;
              break;
            }
          }
          
          if (!found) {
            buckets.push({
              rgb: [r, g, b],
              rSum: r,
              gSum: g,
              bSum: b,
              count: 1
            });
          }
        }
        
        // If image was completely monochrome black/white or transparent
        if (buckets.length === 0) {
          // Check if it's completely black or white
          let hasBlack = false;
          for (let i = 0; i < data.length; i += 4) {
             if (data[i+3] > 50 && data[i] < 50) hasBlack = true;
          }
          
          if (hasBlack) {
            // Monochrome black logo
            resolve({
              primary: "#111111",
              secondary: "#555555",
              background: "#F5F5F7",
              foreground: "#111111",
              confidence: "high"
            });
            return;
          }
          
          resolve({
            primary: "#F0BE47",
            secondary: "#9E7A28",
            background: "#070708",
            foreground: "#FFFFFF",
            confidence: "low"
          });
          return;
        }
        
        // Calculate average color for each bucket
        buckets.forEach(b => {
          b.rgb = [
            Math.round(b.rSum / b.count),
            Math.round(b.gSum / b.count),
            Math.round(b.bSum / b.count)
          ];
        });
        
        // Sort by frequency
        buckets.sort((a, b) => b.count - a.count);
        
        const primaryBucket = buckets[0];
        let secondaryBucket = buckets.length > 1 ? buckets[1] : null;
        
        // Ensure secondary is distinct enough from primary
        if (secondaryBucket && colorDistance(primaryBucket.rgb, secondaryBucket.rgb) < 40) {
          secondaryBucket = buckets.length > 2 ? buckets[2] : null;
        }

        const primaryRgb = primaryBucket.rgb;
        let secondaryRgb;
        
        // If no distinct secondary, derive one
        if (!secondaryBucket) {
          const [h, s, l] = rgbToHsl(...primaryRgb);
          // Darken if light, lighten if dark
          const newL = l > 0.5 ? Math.max(0.1, l - 0.2) : Math.min(0.9, l + 0.2);
          secondaryRgb = hslToRgb(h, s, newL);
        } else {
          secondaryRgb = secondaryBucket.rgb;
        }
        
        const primaryHex = rgbToHex(...primaryRgb);
        const secondaryHex = rgbToHex(...secondaryRgb);
        
        // Determine Background
        const primaryLuminance = getLuminance(...primaryRgb);
        let backgroundHex = "#070708"; // Default dark cinematic
        let foregroundHex = "#FFFFFF";
        
        // If the primary color is very dark, a dark background might not work well
        if (primaryLuminance < 0.15) {
          backgroundHex = "#F5F5F7"; // Light neutral background
          foregroundHex = "#111111";
        }
        
        resolve({
          primary: primaryHex,
          secondary: secondaryHex,
          background: backgroundHex,
          foreground: foregroundHex,
          confidence: "high"
        });
        
      } catch (e) {
        console.error("Color extraction error", e);
        reject(e);
      }
    };
    
    img.onerror = (e) => reject(e);
    img.src = imageUrl;
  });
};
