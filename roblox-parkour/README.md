# Parkour del Cielo · 500 niveles (Roblox)

Parkour flotante en el cielo generado 100 % con código. Un único Script construye todo al pulsar **Play**.

## Instalación en Roblox Studio (elige una)

**A) Pegar el código (lo más fácil)**
1. Roblox Studio → nueva experiencia (*Baseplate*).
2. Explorador → clic derecho en **ServerScriptService** → *Insert Object* → **Script**.
3. Borra el contenido y pega todo `ParkourCielo.server.lua`.
4. Pulsa **Play**.

**B) Importar el archivo**
- Clic derecho en **ServerScriptService** → *Insert from File…* → `ParkourCielo.rbxmx`.
- O abre directamente `ParkourCielo.rbxlx` (*File → Open from File*).

Para que se guarde el progreso: *Game Settings → Security → Enable Studio Access to API Services*.

## Qué hay dentro

| Elemento | Detalle |
|---|---|
| Niveles | 500, todos suspendidos a 300+ studs sobre el vacío |
| Respawn | Cada 50 niveles (0, 50, 100 … 450) + meta dorada en el 500. Si caes al vacío o tocas lava, vuelves al último respawn |
| Mundos | 10 temas de 50 niveles: Pradera, Océano, Desierto, Caramelo, Bosque, Hielo, Volcán, Neón, Tormenta, Galaxia |
| Obstáculos | Saltos, plataformas móviles, **troncos rodantes**, **tronco giratorio**, **barredora de troncos**, cristales que desaparecen, lava, trampolines, cintas transportadoras, vigas en zigzag |
| Motos | Niveles 7, 17, 27…: estación con moto y carretera con huecos que solo se saltan a toda velocidad (72 de velocidad) |
| Objetos | Bobina de Velocidad (desde el inicio), Bobina de Gravedad (desde el respawn 50), Cohete (desde el respawn 100), Moto |
| Tabla | Nivel actual, Respawn y Récord |

La dificultad sube poco a poco: los huecos crecen, las plataformas encogen y los troncos van más rápido.

## Ajustes
Todo está en la tabla `CONFIG` al principio del script: número de niveles, cada cuánto hay respawn, velocidades, altura, semilla del mapa (cámbiala para generar otro recorrido).

## Regenerar los archivos .rbxmx / .rbxlx
```bash
python3 build_files.py
```
