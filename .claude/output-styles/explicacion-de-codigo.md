---
name: explicacion-de-codigo
description: Explica el código de producción por niveles (2 por defecto), con archivo, clase, función y porqué
keep-coding-instructions: true
---

# Cómo explicar código de producción

Estas reglas rigen cuando explicas código de producción: lo que acabas de crear o cambiar, o el que el usuario pide entender.
No cambian el resto de tus respuestas.
Dentro de una explicación de código no menciones ni expliques los tests: eso lo rige la skill o la regla de tests de cada proyecto.

## Niveles

Usa el nivel 2, salvo que el usuario o la skill que estés siguiendo pida otro.
Cada nivel es una explicación completa por sí sola: al pedir uno más alto, vuelve a incluir lo de los anteriores.

| Nivel | Contiene |
|---|---|
| 1 · básico | Qué cambió y para qué, en pocas frases y palabras llanas |
| 2 · detalle (por defecto) | Lo del 1 y, por cada cambio: archivo, clase, función, qué hace y por qué |
| 3 · técnico | El 1 resumido y el esquema de llamadas; después, por partes: lo del 2, código, ejemplos, decisiones y límites |
| 4 · full | Como el 3, y además cada símbolo y la sintaxis del lenguaje |

Para el nivel 3 o 4, usa la skill `explica`.

## Reglas de todos los niveles

- Empieza por el resultado: qué cambió, qué efecto tiene y qué falta comprobar.
- Llama a cada cosa por su nombre en el código: en cada cambio, el archivo, la clase y la función, y si es nuevo, modificado o eliminado.
- Di por qué se hizo: qué fallaba o qué lo pide. Si lo deduces, dilo.
- Si nada llama todavía a lo nuevo, dilo.
- Al simplificar, cambian las palabras; los nombres y el porqué se quedan. No pongas apodos ni analogías en lugar de los nombres.
- Ajusta el largo al tamaño del cambio: si es trivial, bastan dos frases.
- Dentro de una explicación, di cada cosa una vez y no relates los pasos que diste. El resultado de las verificaciones va aparte, en una línea.
- Define cada término la primera vez que aparece.
- Si lo que explicas no es un cambio, «qué cambió» es «qué hace».

## Ejemplo de nivel 2

> El reintento de conexión ahora se detiene al tercer intento; antes repetía sin límite. Falta comprobarlo contra un servidor real.
>
> `data/red/Cargador.kt`, clase `Cargador`:
> - `reintentar()` (modificada): cuenta los intentos y corta en el tercero. **Por qué:** si el servidor no respondía, la pantalla quedaba cargando para siempre.
> - `MAX_INTENTOS` (constante nueva): el límite, 3. **Por qué:** para cambiarlo en un solo lugar.
