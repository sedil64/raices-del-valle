# Pendientes y decisiones — Raíces del Valle

Documento vivo. Aquí va **todo lo que falta decidir o hacer** y **lo que ya se decidió**, para que nada se quede solo en el chat.

**Cómo se usa**
1. Toda duda o propuesta nueva entra en **Pendientes** con la plantilla de abajo y la siguiente ID libre (`P-###`).
2. Cuando se decide, la ficha **pasa a Decisiones tomadas** con la fecha y lo decidido, y se actualiza el GDD.
3. Si una decisión cambia más adelante, no se borra: se añade una ficha nueva que diga a cuál reemplaza.

**Estados:** 🔴 Bloquea (impide avanzar) · 🟡 Abierto · 🔵 Propuesta lista para revisar · ⏸️ Aplazado (para después del MVP)

---

## Plantilla (copiar y pegar)

```markdown
### P-000 · Título corto
- **Estado:** 🟡 Abierto
- **Área:** Diseño | Arte | Audio | Técnico | Narrativa | Producción
- **Hito:** M0–M7 / Post-MVP
- **Pregunta:** ¿Qué hay que decidir?
- **Opciones:**
  - A) …
  - B) …
- **Propuesta:** Opción recomendada y por qué.
- **Impacto:** Qué sistemas o archivos cambia.
- **Notas:** —
```

Para mover una ficha a **Decisiones tomadas**:

```markdown
### D-000 · Título corto (antes P-000)
- **Fecha:** AAAA-MM-DD
- **Decisión:** Lo que se eligió.
- **Motivo:** Por qué.
- **Reflejado en:** GDD §X.X
```

---

## Pendientes


### P-005 · Nombre definitivo del juego y del valle
- **Estado:** ⏸️ Aplazado
- **Área:** Narrativa
- **Hito:** Post-MVP
- **Pregunta:** ¿Nos quedamos con "Raíces del Valle" / "Valle de Ilwen" o buscamos otro nombre?
- **Propuesta:** Usar el provisional hasta el vertical slice y comprobar entonces que el nombre esté libre (tiendas y marcas).
- **Impacto:** Título, logo, nombre del repo y textos.

### P-006 · Romance
- **Estado:** ⏸️ Aplazado
- **Área:** Diseño / Narrativa
- **Hito:** Post-MVP
- **Pregunta:** ¿Habrá romance y boda con los NPCs?
- **Opciones:**
  - A) Sí, con algunos NPCs, a partir de 8 corazones
  - B) Solo amistad profunda
  - C) No
- **Propuesta:** Dejarlo abierto, pero preparar el sistema de amistad para poder añadir romance después (corazones 9–10 y flags).
- **Impacto:** `NPCData`, escenas de corazones y casa.

### P-007 · Multijugador
- **Estado:** ⏸️ Aplazado
- **Área:** Técnico
- **Hito:** Post-MVP
- **Pregunta:** ¿Habrá cooperativo local u online?
- **Propuesta:** No en el MVP. Aun así, mantener el estado del mundo separado del jugador (`WorldState` / `PlayerState`) para no cerrar la puerta.
- **Impacto:** Arquitectura de autoloads y guardado.

### P-008 · Formato de diálogos
- **Estado:** 🟡 Abierto
- **Área:** Técnico
- **Hito:** M3
- **Pregunta:** ¿Diálogos en JSON propio o con el plugin Dialogic?
- **Opciones:**
  - A) JSON propio: control total y sin dependencias
  - B) Dialogic: editor visual y más rápido de escribir
- **Propuesta:** A en el M3 (con 3 NPCs basta), y revisarlo si escribir los diálogos se vuelve lento.
- **Impacto:** `DialogueManager`.
- **Notas:** De momento las frases van en el `.tres` de cada vecino (`NPCData`) y se muestran con `dialogo_ui.gd`. Falta decidir el formato para conversaciones con opciones.

### P-009 · Castigo al morir en las grutas
- **Estado:** 🔵 Propuesta lista para revisar
- **Área:** Diseño
- **Hito:** M5
- **Pregunta:** ¿Qué pierdes al caer en combate?
- **Opciones:**
  - A) Algunos objetos de la mochila al azar (no herramientas ni armas)
  - B) Un % del oro
  - C) Nada; solo vuelves a casa y el día se acaba
- **Propuesta:** A, pero que nunca sean herramientas, armas ni objetos de misión.
- **Impacto:** Inventario y combate.

### P-010 · Frecuencia de enemigos en la superficie
- **Estado:** 🟡 Abierto
- **Área:** Diseño
- **Hito:** M5
- **Pregunta:** ¿Con qué frecuencia aparece la *niebla espiritual* con enemigos fuera de las grutas?
- **Propuesta:** Alrededor del 10 % de las noches, nunca en la granja, solo en el bosque y los caminos. Que se pueda desactivar en las opciones ("modo tranquilo").
- **Impacto:** Clima y spawns.

### P-011 · Nombres y personalidad de los 6 NPCs del MVP
- **Estado:** 🟡 Abierto
- **Área:** Narrativa
- **Hito:** M3
- **Pregunta:** Nombres, aspecto, gustos e historia de la tendera, el herrero, la sanadora, el niño, el pescador y la forastera.
- **Propuesta:** Escribir una ficha por NPC en `docs/npcs/`.
- **Ya hecho (provisional, por confirmar):** Olaya (tendera), Bastián (herrero) e Irune (sanadora), con aspecto, horario y frases en `resources/npcs/`. Faltan el niño, el pescador y la forastera, y los gustos de todos.
- **Impacto:** `NPCData` y diálogos.

### P-012 · Opciones del creador de personaje
- **Estado:** 🟡 Abierto
- **Área:** Arte
- **Hito:** M2
- **Pregunta:** ¿Cuántas opciones hay en el MVP?
- **Ya hecho (D-008):** 2 cuerpos, 6 peinados, 3 prendas más la ropa básica, 4 accesorios, y colores libres para piel, pelo, ojos, ropa (2 zonas) y calzado. Las paletas sugeridas están en `AparienciaPersonaje`.
- **Falta:** la pantalla del creador (M2). ¿Colores libres con selector o solo de las paletas? ¿Se elige nombre del personaje y de la granja?
- **Impacto:** UI del creador y guardado.

### P-013 · Clima (lluvia que riega sola)
- **Estado:** 🟡 Abierto
- **Área:** Diseño / Técnico
- **Hito:** M2 o M7
- **Pregunta:** El GDD (§3.1) pide sol, lluvia, tormenta y niebla espiritual. ¿Cuándo lo metemos?
- **Propuesta:** Lluvia sencilla en el M2 (partículas, cielo gris y riega todas las celdas). Tormenta y niebla espiritual en el M7, junto con los Numen.
- **Impacto:** TimeManager (clima del día siguiente), DiaNoche y FarmGrid.

### P-015 · Arrastrar objetos en la mochila y soltar/tirar objetos
- **Estado:** 🟡 Abierto
- **Área:** UI
- **Hito:** M2
- **Pregunta:** Ahora se mueven con clic + clic. ¿Hace falta arrastrar con el ratón, dividir pilas (clic derecho) y tirar objetos al suelo?
- **Propuesta:** Dividir pilas con clic derecho, sí. Arrastrar y tirar al suelo, más adelante.
- **Impacto:** `inventario_ui.gd`.

### P-016 · ¿Quitar el puesto de semillas de la granja?
- **Estado:** 🔵 Propuesta lista para revisar
- **Área:** Diseño
- **Hito:** M3
- **Pregunta:** D-011 lo puso solo "mientras no haya pueblo". Ahora Olaya vende lo mismo en Ilwen y están los dos.
- **Propuesta:** Quitarlo, para que ir al pueblo tenga sentido.
- **Impacto:** `main.tscn` y `tests/test_granja.gd` (usa el puesto de la granja).

---

## Decisiones tomadas

### D-001 · Estilo visual y plataforma
- **Fecha:** 2026-12-19
- **Decisión:** 3D low-poly con textura de paleta única. PC primero (teclado, ratón y mando).
- **Motivo:** Preferencia del usuario. La paleta única evita el problema de JPEG en los .glb que hubo en ZERUQ.
- **Reflejado en:** GDD §5, §7

### D-002 · Ambientación
- **Fecha:** 2026-12-19
- **Decisión:** Fantasía con espíritus de la tierra (Numen) y un valle marchito que se restaura.
- **Reflejado en:** GDD §1, §3.8

### D-003 · Sistemas del MVP
- **Fecha:** 2026-12-19
- **Decisión:** Cultivos y estaciones, animales, pueblo y amistades, pesca, minería y combate. Se recorta en profundidad: solo la primavera.
- **Reflejado en:** GDD §3, §8

### D-004 · Protagonista personalizable (antes P-001)
- **Fecha:** 2026-12-19
- **Decisión:** El protagonista se personaliza al empezar (cuerpo, piel, pelo, ojos y ropa) y la ropa se puede cambiar después.
- **Reflejado en:** GDD §5

### D-005 · Herramientas y armas (antes P-002)
- **Fecha:** 2026-12-19
- **Decisión:** Las herramientas también sirven de arma (poco daño), y además hay armas específicas: vara, espada y martillo en el MVP, y honda más adelante.
- **Reflejado en:** GDD §3.7

### D-006 · Nombre provisional (antes P-003)
- **Fecha:** 2026-12-19
- **Decisión:** "Raíces del Valle" queda como título provisional. El nombre definitivo se decide en P-005.
- **Reflejado en:** GDD (cabecera)

### D-007 · Repositorio remoto (antes P-004)
- **Fecha:** 2026-12-20
- **Decisión:** Repo privado en GitHub `sedil64/raices-del-valle`, con commits directos a `main`.
- **Reflejado en:** —

### D-008 · Personajes modulares generados por código (antes P-013)
- **Fecha:** 2026-12-20
- **Decisión:** Adaptar el generador de aldeanos de Sky Explorer en lugar de usar modelos de Tripo: 2 cuerpos con el mismo esqueleto, piezas sueltas de pelo, ropa y accesorios, y colores por zona. Sirve también para los NPCs. Tripo queda para los personajes especiales.
- **Motivo:** Los modelos de Tripo vienen fusionados y con textura, así que no se pueden personalizar. El generador ya usaba paleta y estilo chibi, y no gasta créditos.
- **Reflejado en:** `docs/PIPELINE_PERSONAJES.md`, GDD §5

### D-009 · Ciclo del día (M1)
- **Fecha:** 2026-12-20
- **Decisión:** Día de 6:00 a 2:00 con 45 s reales por hora (unos 15 min por día). Se duerme en la puerta de casa y se guarda al dormir. Desmayarse a las 2:00 cuesta la mitad de la energía y el 10 % del oro (máximo 500 G). Energía de 100: azada 2, regadera 1, sembrar 0.
- **Reflejado en:** GDD §3.1, §3.2

### D-010 · Inventario (adelanto del M2)
- **Fecha:** 2026-12-20
- **Decisión:** Mochila de 18 casillas (2 filas de 9) con la primera fila como barra rápida. Se abre con Tab o I y para el tiempo. El objeto seleccionado se ve en la mano. Los objetos son `ItemData` con icono y modelo generados en Blender.
- **Reflejado en:** GDD §3.10

### D-011 · Caja de envío y puesto de semillas (M2)
- **Fecha:** 2026-12-21
- **Decisión:** Con E en la caja de envío se mete toda la pila que llevas en la mano. Con la mano vacía se saca lo último que metiste. Lo de la caja se cobra al dormir, también si te desmayas (después de la multa), y el total sale en la pantalla del nuevo día. Mientras no haya pueblo, un puesto de semillas junto a la granja (9:00–18:00) vende nabo lunar (20 G), zanahoria de sol (35 G) y fresa de rocío (60 G, rebrota). La zanahoria de sol sustituye a la papa de la lista del GDD.
- **Motivo:** Cerrar el ciclo sembrar → vender → comprar antes del pueblo, sin depender de los NPCs del M3.
- **Reflejado en:** GDD §3.3, §3.9, §8

### D-012 · Menú de inicio, 3 ranuras y pausa (antes P-014)
- **Fecha:** 2026-12-21
- **Decisión:** El juego arranca en un menú de inicio (Continuar, Nueva partida, Cargar, Opciones, Salir) con la granja al atardecer de fondo. Hay 3 ranuras de guardado (`user://partida_<n>.json`); "Continuar" abre la última guardada. La partida antigua (`partida.json`) pasa sola a la ranura 1. Empezar una partida nueva en una ranura ocupada pide confirmación y la borra. Esc abre la pausa (seguir, opciones, volver al menú, salir), que avisa de que se pierde lo hecho desde la última vez que dormiste. Las opciones (pantalla completa y volumen) se guardan aparte, en `user://opciones.cfg`.
- **Pendiente:** cuando exista el creador de personaje (P-012), "Nueva partida" pasará por él.
- **Reflejado en:** GDD §8

### D-013 · Decorado con modelos propios
- **Fecha:** 2026-12-22
- **Decisión:** Los modelos de Sculta (`assets/entorno/` y `assets/cultivos/`) sustituyen a las cajas y conos provisionales en la granja, el pueblo y el menú. El suelo y la hierba son shaders sin texturas. `Decorado` agrupa árboles, valla, hierba y flores en MultiMesh. Los caminos se definen en la constante `CAMINOS` de cada zona, y la hierba los respeta sola.
- **Motivo:** Que el entorno esté a la altura de la casa y del protagonista sin cargar la gráfica.
- **Reflejado en:** `tools/sculta/README.md`
