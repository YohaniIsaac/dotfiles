---
name: explica
description: Explicar código de producción en un nivel de profundidad (1 básico, 2 detalle, 3 técnico, 4 full). Úsala cuando el usuario pida que le expliquen código o un cambio de forma más simple o con más detalle, o nombre un nivel («nivel 3», «full»). No es para tests.
argument-hint: "[1-4] [archivo, clase, función o commit]"
---

# Explicar código por niveles

Entrada: `$ARGUMENTS`. Un nivel (1 a 4, o básico, detalle, técnico, full) y qué explicar, en cualquier orden.

El nivel es, en este orden: el que pida el usuario; si pide «más simple» o «con más detalle», uno menos o uno más que la explicación anterior; si no, 2.

Las reglas de todos los niveles y lo que contiene cada uno están en el estilo de salida `explicacion-de-codigo`. Si no está activo, léelo en `~/.claude/output-styles/explicacion-de-codigo.md`.

Explicar es de solo lectura: no cambies código.

## Qué explicar

1. Lo que nombre el usuario.
2. Si no nombra nada, el último cambio de la conversación.
3. Si la conversación no tiene cambios, lo que no está comiteado (`git status`, `git diff HEAD`); con el árbol limpio, el último commit.

Deja fuera los archivos de test.

## Antes de explicar

Lee el código que vas a explicar, sus tipos y quién lo llama. No expliques de memoria.

## Niveles 3 y 4

1. **En general:** lo del nivel 1, resumido.
2. **Esquema:** árbol de llamadas de punta a punta, con la letra de cada parte (A, B, C) en el orden en que se ejecutan. Marca lo que todavía no existe.
3. **Por partes**, una por letra:
   - Dónde está: archivo, clase y función, y si es nuevo o modificado.
   - Qué hace y por qué.
   - El código, citado tal cual; marca con `...` lo que omites. Si trae un comentario en inglés, tradúcelo debajo.
   - Decisiones y límites: qué pasa si falla, qué alternativa se descartó, qué no cubre.
   - Un ejemplo con valores reales cuando ayude a ver qué decide.
4. Solo en el nivel 4, en cada parte, después del código: **cada símbolo**, de dónde sale (código propio, Android o la plataforma, una librería o el lenguaje) y qué hace ahí, más la sintaxis que no sea obvia y las anotaciones. Supón que quien lee está aprendiendo el lenguaje y la plataforma.

Si hay más de cinco partes, da «En general» y el esquema completos, lista las partes y pregunta por cuál seguir.
