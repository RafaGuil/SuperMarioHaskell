-- Dibujo del mundo con Gloss (funciones puras que devuelven Picture).
module Render
  ( dibujarMundo
  ) where

import qualified Data.Map as Map
import Graphics.Gloss

import Jugador (faseAnim, mirandoDcha, vidas, puntuacion)
import Mundo (Mundo(..), camaraX)
import Nivel (NivelData(..), DatosEnemigo(..))
import Objeto (Objeto(..), Enemigo(..))
import Sprites (buscarFrames, elegirFrame)
import Jugador (elegirAccion)
import Objeto (vivo)
import Sprites (Sprites(..))
import Tipos (Accion(..), EstadoJuego(..))

-- Ancho de cada imagen de fondo en el mundo.
anchoFondo :: Float
anchoFondo = 1000

-- Escena completa: fondos, objetos y jugador con la cámara siguiendo al jugador, más el HUD fijo.
dibujarMundo :: Mundo -> Picture
dibujarMundo m = Pictures ([escena, dibujarHUD m] ++ mensaje (estadoM m))
  where
    escena = translate (- camaraX m) 0 (Pictures (fondosVisibles m ++ plataformas ++ metas ++ enemigos ++ [dibujarJugador m]))
    ss          = spritesM m
    plataformas = [dibujarConSprite (plataforma ss) (greyN 0.5) p | p <- plataformasM m]
    metas       = [dibujarConSprite (meta ss) green mt | mt <- metasM m]
    enemigos    = [dibujarEnemigo m e | e <- Map.elems (enemigosM m), vivo e]

-- Fondos que se repiten cada 1000 unidades alrededor de la cámara.
fondosVisibles :: Mundo -> [Picture]
fondosVisibles m
  | null imgs || null idxs = []
  | otherwise = [translate (fromIntegral k * anchoFondo + anchoFondo / 2) 0 (imagen k) | k <- [k0 - 1 .. k0 + 1]]
  where
    imgs   = fondo (spritesM m)
    idxs   = fondos (nivelM m)
    k0     = floor (camaraX m / anchoFondo) :: Int
    imagen k = imgs !! ((idxs !! (k `mod` length idxs)) `mod` length imgs)

-- Dibuja un objeto con el primer fotograma de una lista, o con un rectángulo de color si no hay.
dibujarConSprite :: Objeto a => [Picture] -> Color -> a -> Picture
dibujarConSprite []      col o = rectanguloDe col o
dibujarConSprite (img:_) _   o = translate (x + w / 2) (y + h / 2) img
  where (x, y, w, h) = boundingBox o

-- Rectángulo sólido del color dado con la caja del objeto.
rectanguloDe :: Objeto a => Color -> a -> Picture
rectanguloDe col o = translate (x + w / 2) (y + h / 2) (color col (rectangleSolid w h))
  where (x, y, w, h) = boundingBox o

-- Un enemigo con su sprite escalado a su tamaño y mirando hacia donde se mueve.
dibujarEnemigo :: Mundo -> Enemigo -> Picture
dibujarEnemigo m e
  | null frames = rectanguloDe red e
  | otherwise   = translate x y (scale (sentido * w / 100) (h / 100) (elegirFrame (tiempoM m * 8) frames))
  where
    (x, y)  = posEnemigo e
    (w, h)  = dimEnemigo e
    sentido = if fst (velEnemigo e) < 0 then -1 else 1
    tipo    = maybe "" tipoSprite (Map.lookup (idEnemigo e) (enemigosData (nivelM m)))
    frames  = buscarFrames tipo Caminar (spritesM m)

-- El jugador con el fotograma de su acción, reflejado si mira a la izquierda.
dibujarJugador :: Mundo -> Picture
dibujarJugador m
  | null frames = rectanguloDe blue j
  | otherwise   = translate x y (scale sentido 1 (elegirFrame (faseAnim j) frames))
  where
    j       = jugadorM m
    (x, y)  = posicion j
    sentido = if mirandoDcha j then 1 else -1
    frames  = buscarFrames "jugador" (elegirAccion j) (spritesM m)

-- Texto fijo arriba a la izquierda con el nivel, las vidas y los puntos.
dibujarHUD :: Mundo -> Picture
dibujarHUD m = translate (-380) 270 (textoBlanco 0.15 txt)
  where
    j   = jugadorM m
    txt = "Nivel: " ++ show (nivelNum m) ++ "   Vidas: " ++ show (vidas j) ++ "   Puntos: " ++ show (puntuacion j)

-- Mensaje grande en el centro según el estado (ninguno mientras se juega).
mensaje :: EstadoJuego -> [Picture]
mensaje Jugando         = []
mensaje PierdeVida      = [textoCentro "HAS PERDIDO UNA VIDA"]
mensaje GameOver        = [textoCentro "GAME OVER", avisoSalir]
mensaje NivelCompletado = [textoCentro "NIVEL COMPLETADO", avisoSalir]

-- Texto grande centrado en la pantalla.
textoCentro :: String -> Picture
textoCentro s = translate (- fromIntegral (length s) * 13) 0 (textoBlanco 0.3 s)

-- Aviso de cómo salir cuando la partida ha terminado.
avisoSalir :: Picture
avisoSalir = translate (-150) (-60) (textoBlanco 0.15 "Cierra la ventana para salir")

-- Texto blanco en negrita (se dibuja varias veces un poco desplazado) con sombra negra. (texto normal no se ve con las imagenes de fondo)
textoBlanco :: Float -> String -> Picture
textoBlanco esc s = Pictures ([capa black (dx + g, dy - g) | (dx, dy) <- trazo] ++ [capa white d | d <- trazo])
  where
    g     = esc * 10
    trazo = [(0, 0), (g / 2, 0), (0, g / 2), (g / 2, g / 2)]
    capa c (dx, dy) = translate dx dy (scale esc esc (color c (text s)))