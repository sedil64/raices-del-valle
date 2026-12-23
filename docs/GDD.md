# Raíces del Valle — GDD (borrador v0.1)

> Título provisional. Juego de granja y vida tranquila con fantasía de espíritus, 3D low-poly, Godot 4.7, PC primero.

## 1. Concepto

**Premisa.** El Valle de Ilwen se marchitó cuando sus espíritus de la tierra (los **Numen**) cayeron en un sueño profundo tras la *Sequía Gris*. Heredas la granja de tu abuela, la última guardiana del valle. Cultivar, cuidar animales y ayudar al pueblo devuelve **Vitalidad** a la tierra; con ella despiertas a los Numen, que abren zonas nuevas y te dan habilidades.

**Pilares**
1. **Ritmo tranquilo y con propósito.** Cada día cuenta, pero nunca te castiga.
2. **La tierra responde.** Lo que cultivas cambia el valle de forma visible (color, flora, espíritus).
3. **Comunidad.** Los vecinos tienen rutinas, historias y te recuerdan.
4. **Aventura ligera.** Las grutas tienen combate sencillo: *purificas* criaturas corruptas, no las matas.

**Referencias de género:** juegos de granja y vida tranquila en general, más action-RPG ligero en las mazmorras. El mundo, los personajes y el arte son propios.

## 2. Bucles de juego

- **Diario:** despertar → regar/cosechar/animales → vender o fabricar → elegir: pueblo, pesca o grutas → dormir (guarda la partida).
- **Estacional (28 días):** cultivos propios de cada estación, un festival por estación y una ofrenda a un Numen.
- **Largo plazo:** despertar a los 4 Numen mayores → restaurar el valle → final abierto (se sigue jugando).

## 3. Sistemas

### 3.1 Tiempo y estaciones
- Día de 6:00 a 2:00; 1 hora del juego ≈ 45 s reales (un día ≈ 15 min).
- Si a las 2:00 sigues fuera, te desmayas: pierdes un poco de oro y amaneces en casa.
- 4 estaciones de 28 días. El clima (sol, lluvia, tormenta y niebla espiritual) cambia por día; la lluvia riega sola.

### 3.2 Energía
- Barra de energía: las herramientas y el combate la gastan, y comer la recupera.
- Al dormir se recupera completa; si te desmayaste, solo a la mitad.

### 3.3 Cultivos
- Terreno en cuadrícula: labrar (azada) → sembrar → regar (regadera) → crecer por etapas → cosechar.
- Cada cultivo es un recurso `CropData` (estaciones, días por etapa, si rebrota, precio).
- Un cultivo sin regar no crece ese día; si cambia la estación y no es la suya, se marchita.
- **Cultivos espirituales:** semillas raras que solo crecen cerca de un santuario de Numen despierto.
- MVP: 6 cultivos de primavera (nabo lunar, zanahoria de sol, fresa de rocío, rábano brillante, judía trepadora y flor de ofrenda). Hechos: nabo lunar, zanahoria de sol y fresa de rocío (rebrota).

### 3.4 Animales
- Gallinero y establo. Si los alimentas y acaricias a diario, su afecto (0–5) sube y la calidad del producto mejora.
- MVP: gallina (huevo) y vaca (leche). Más adelante: oveja y un **animal espiritual** (ciervo de musgo).

### 3.5 Pueblo y amistades
- NPCs con horario según la hora, el día de la semana, el clima y la estación.
- Amistad de 0 a 10 corazones. Sube al hablar a diario (+), con regalos (gustan/encantan/disgustan) y con misiones.
- Escenas al llegar a 2, 4, 6 y 8 corazones. El romance queda fuera del MVP.
- MVP: 6 NPCs (la tendera, el herrero, la sanadora, un niño, el pescador viejo y una forastera misteriosa ligada a los Numen).

### 3.6 Pesca
- Minijuego con el tiempo justo: lanzar → esperar el tirón → mantener al pez dentro de una barra.
- Los peces dependen del lugar, la hora, la estación y el clima. MVP: 8 especies, 2 lugares (río y lago).

### 3.7 Grutas, minería y combate
- **Grutas del Eco:** pisos semi-procedurales (salas prefabricadas combinadas). MVP: 10 pisos y un ascensor cada 5.
- Minería: romper rocas para sacar piedra, cobre, hierro y cristal de eco. Sirven para mejorar herramientas y fabricar.
- **Combate de acción ligero:**
  - **Las herramientas también son armas:** con la azada, el hacha o el pico se puede atacar, pero hacen poco daño y gastan más energía. Sirven para salir de un apuro.
  - **Armas específicas:** son más eficaces y cada tipo tiene su propio estilo:
    - *Vara de purificación* (arma inicial): combo de 3, alcance medio y equilibrada.
    - *Espada ligera*: rápida y de poco alcance.
    - *Martillo de piedra*: lento, golpe en área, rompe armaduras.
    - *Honda espiritual*: a distancia, con munición fabricable (más adelante).
  - Las armas se consiguen en el herrero, en cofres de las grutas o como recompensa de un Numen, y se mejoran con minerales. MVP: vara, espada y martillo.
  - Esquiva con un poco de invulnerabilidad y uso de consumibles.
  - Los enemigos son **Marchitos** (criaturas corruptas). Al derrotarlos se purifican y sueltan materiales.
  - Morir te expulsa de la gruta: pierdes algunos objetos de la mochila (no las herramientas).
- Enemigos del MVP: babosa de ceniza (cuerpo a cuerpo lento), murciélago gris (vuela y embiste) y gólem de grava (con armadura). Jefe en el piso 10: **el Guardián Hueco**.
- El combate también puede aparecer en la superficie durante la *niebla espiritual* (de noche, poco frecuente). Sirve de variedad, no de amenaza constante.

### 3.8 Numen y progresión
- Vitalidad del valle: un medidor global que sube con lo que cosechas, los animales felices, las misiones completadas y las criaturas purificadas.
- Cada Numen despierta al llegar a cierto nivel de Vitalidad y con una ofrenda en su santuario. Abre zonas nuevas y da una habilidad pasiva o activa.
- Numen mayores: **Brota** (tierra/cultivos), **Ondina** (agua/pesca), **Kael** (piedra/grutas) y **Vela** (viento/clima). El MVP solo incluye a Brota.

### 3.9 Economía y fabricación
- Caja de envío junto a la casa (se cobra por la noche) y la tienda del pueblo. Hasta el pueblo (M3) hay un puesto de semillas junto a la granja, abierto de 9:00 a 18:00.
- Mejora de herramientas en el herrero: cobre → hierro → cristal (cada nivel tarda 2 días).
- Fabricación básica: aspersor, cerca, abono, cebo y comida curativa.

### 3.10 Inventario
- Mochila de 18 casillas (2 filas de 9) al principio, ampliable a 27 y 36. La primera fila es la barra rápida (teclas 1–9).
- Lo que tienes seleccionado se ve en la mano del personaje. Las semillas se gastan al sembrar y la cosecha va a la mochila (si está llena, no se cosecha).
- Mientras la mochila está abierta el tiempo se para.
- Cofres en la granja.

## 4. Mundo (MVP)
- **Granja** (exterior y casa), **Pueblo de Ilwen**, **Bosque del Santuario** (el santuario de Brota y el río), **Lago** y **Grutas del Eco**.
- Cada zona es una escena aparte con transiciones; no hay mundo abierto continuo. Técnicamente, `main.tscn` las tiene todas cargadas y separadas (el pueblo está en x=200), así la granja sigue viva y se guarda aunque duermas fuera.

## 5. Arte y audio
- **3D low-poly** con colores planos: **una sola textura de paleta** (atlas de degradados) para todos los modelos. Así no hay texturas JPEG dentro de los .glb (el problema que tuvimos en ZERUQ) y se cambia el estilo de todo a la vez.
- Cámara en tres cuartos, fija y con giro de 90° (Q/R). Zoom limitado.
- Iluminación por hora del día (DirectionalLight + WorldEnvironment interpolados) y tinte por estación.
- La Vitalidad se ve: al principio el valle está desaturado y con plantas secas; al restaurarlo gana color y flores.
- Personajes chibi (unas 3 cabezas de alto).
- **Protagonista personalizable** al empezar: tipo de cuerpo, tono de piel, peinado y color de pelo, ojos y ropa inicial. La ropa se cambia en el armario de casa y hay prendas nuevas en la tienda. Técnicamente: personajes modulares generados por código en Blender (2 cuerpos con el mismo esqueleto, piezas sueltas y colores por zona). Ver `PIPELINE_PERSONAJES.md`. Los NPCs usan el mismo sistema.
- Animaciones: idle, caminar, correr, usar herramienta, atacar, esquivar y recibir daño.
- Audio: un tema por estación (día y noche) y otro para las grutas. SFX suaves; nada estridente.

## 6. Controles (PC)
| Acción | Teclado/ratón | Mando |
|---|---|---|
| Mover | WASD | Stick izq. |
| Usar herramienta / atacar | Clic izq. | X / □ |
| Interactuar / hablar | E / clic der. | A / ✕ |
| Esquivar | Espacio | B / ○ |
| Barra rápida | 1–0, rueda | LB / RB |
| Inventario | Tab | Y / △ |
| Girar cámara | Q / R | Stick der. |

## 7. Arquitectura técnica (Godot 4.7)
- **Renderer:** Forward+ en PC (Compatibility se deja para el futuro port a móvil).
- **Autoloads:** `TimeManager`, `EventBus` (señales globales), `Inventory`, `SaveManager`, `WorldState` (Vitalidad, Numen y flags), `DialogueManager`.
- **Datos como Resources:** `ItemData`, `CropData`, `AnimalData`, `NPCData` (horarios y gustos), `FishData`, `EnemyData`.
- **Granja:** `GridMap` para el suelo más un diccionario `Vector2i → TileState` (labrado, regado, cultivo y etapa). Los cultivos son escenas instanciadas.
- **NPCs:** `NavigationAgent3D` y un horario de nodos de destino por hora.
- **Combate:** `Hurtbox`/`Hitbox` como `Area3D`, una máquina de estados para el jugador y los enemigos, y componente `Health`.
- **Guardado:** JSON en `user://`, solo al dormir (más un guardado de seguridad al salir).
- **Diálogos:** archivos JSON o recursos propios; más adelante se valorará Dialogic.

## 8. Alcance y hoja de ruta
El MVP incluye todos los sistemas, así que se recorta en **profundidad** y no en cantidad: **una estación (primavera) completa y jugable**.

| Hito | Contenido |
|---|---|
| ✅ M0 – Prototipo | Proyecto, personaje moviéndose, cámara y una parcela de granja con labrar, sembrar y regar |
| ✅ M1 – Ciclo del día | TimeManager, dormir, crecimiento de cultivos, energía y guardado |
| M2 – Economía | ✅ Inventario, ✅ caja de envío, ✅ tienda, ✅ menú de inicio y ranuras, HUD y creador de personaje |
| M3 – Pueblo | ✅ Pueblo de Ilwen, ✅ 3 NPCs con horario, ✅ diálogo básico, regalos y amistad |
| M4 – Animales | Gallinero, establo, gallina y vaca |
| M5 – Grutas | Pisos, minería, combate, 3 enemigos y el jefe |
| M6 – Pesca | Minijuego y 8 peces |
| M7 – Numen | Vitalidad, el santuario de Brota, el valle cambiando de aspecto y el festival de primavera |
| **Vertical slice** | Primavera completa con 6 NPCs y pulido |

## 9. Pendientes y decisiones
Se llevan en [`PENDIENTES.md`](PENDIENTES.md).
