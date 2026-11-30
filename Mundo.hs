-- Estado del mundo del juego y su paso de simulación.
module Mundo
  ( Mundo(..)
  , posInicial, camaraX
  , construirMundo, actualizarMundo
  , guardarHistorial, deshacer
  , manejarEvento
  ) where

import qualified Data.Map as Map
import Graphics.Gloss.Interface.IO.Game (Event(..), Key(..), KeyState(..), SpecialKey(..))

import Jugador (Jugador, posJugador, vidas)
import Nivel (NivelData(..))
import Objeto (Enemigo, Meta, Plataforma, animar)
import qualified Pila as P
import Sprites (Sprites)
import Tipos (EstadoJuego(..), Vector2)


import Provisional (reaparecer, crearJugador, gridAPlataformas, metasDesdeMatriz, enemigosDesdeMatriz,
                    correr, pararX, saltar, agachar, levantar,
                    aplicarGravedad, moverYResolver, resolverColisionEnemigos, resolverCaida, tocaMeta)

-- Todo lo que existe en el mundo en un instante.
data Mundo = Mundo
  { jugadorM     :: Jugador
  , enemigosM    :: Map.Map Int Enemigo
  , plataformasM :: [Plataforma]
  , metasM       :: [Meta]
  , tiempoM      :: Float
  , estadoM      :: EstadoJuego       -- jugando / pierdeVida / GameOver / NivelCompletado
  , esperaM      :: Maybe Float       -- instante en que se perdió la última vida
  , nivelNum     :: Int               -- numero del nivel
  , nivelM       :: NivelData         -- datos leidos del nivel del fichero
  , spritesM     :: Sprites           -- las imagenes cargadas
  , historialM   :: P.Pila Vector2    -- posiciones anteriores (para deshacer)
  , registradaM  :: Bool              -- ¿ya se anotó la puntuación final?
  } deriving (Eq, Show)

posInicial :: Vector2
posInicial = (90,200)

camaraX :: Mundo -> Float
camaraX m = fst (posJugador (jugadorM m))

-- Apila la posición actual del jugador en el historial.
guardarHistorial :: Mundo -> Mundo
guardarHistorial m = m { historialM = P.apila (posJugador (jugadorM m)) (historialM m) }

-- Vuelve el jugador (en reposo) a la última posición guardada y la quita del historial.
deshacer :: Mundo -> Mundo
deshacer m
  | P.esVacia (historialM m) = m
  | otherwise = m { jugadorM = reaparecer (P.cima (historialM m)) (jugadorM m), historialM = P.desapila (historialM m) }


-- Mundo inicial de un nivel: jugador en posInicial y objetos sacados de la matriz.
construirMundo :: Int -> NivelData -> Int -> Int -> Sprites -> Mundo
construirMundo n nd v p ss = Mundo
  { jugadorM     = crearJugador posInicial v p
  , enemigosM    = enemigosDesdeMatriz (enemigosData nd) m
  , plataformasM = gridAPlataformas m
  , metasM       = metasDesdeMatriz (metaOffset nd) m
  , tiempoM      = 0
  , estadoM      = Jugando
  , esperaM      = Nothing
  , nivelNum     = n
  , nivelM       = nd
  , spritesM     = ss
  , historialM   = P.vacia
  , registradaM  = False
  }
  where
    m = matrizNivel nd      -- la matriz, para no repetirla


-- Reacciona al teclado, solo mientras se está jugando.
manejarEvento :: Event -> Mundo -> Mundo
manejarEvento ev m
  | estadoM m /= Jugando = m
  | otherwise            = teclas ev m

-- Qué hace cada tecla.
teclas :: Event -> Mundo -> Mundo
teclas (EventKey (SpecialKey KeyRight) Down _ _) m = cambiarJugador (correr 100) (guardarHistorial m)
teclas (EventKey (SpecialKey KeyLeft)  Down _ _) m = cambiarJugador (correr (-100)) (guardarHistorial m)
teclas (EventKey (SpecialKey KeyRight) Up   _ _) m = cambiarJugador pararX m
teclas (EventKey (SpecialKey KeyLeft)  Up   _ _) m = cambiarJugador pararX m
teclas (EventKey (SpecialKey KeyUp)    Down _ _) m = cambiarJugador (saltar  (plataformasM m)) m
teclas (EventKey (SpecialKey KeyDown)  Down _ _) m = cambiarJugador (agachar (plataformasM m)) m
teclas (EventKey (SpecialKey KeyDown)  Up   _ _) m = cambiarJugador levantar m
teclas (EventKey (Char 'u')            Down _ _) m = deshacer m
teclas _ m = m

-- Aplica una función al jugador del mundo.
cambiarJugador :: (Jugador -> Jugador) -> Mundo -> Mundo
cambiarJugador f m = m { jugadorM = f (jugadorM m) }


-- Avanza dt segundos: siempre suma el tiempo y, según el estado, juega o espera.
actualizarMundo :: Float -> Mundo -> Mundo
actualizarMundo dt m = m' { tiempoM = tiempoM m + dt } -- m' es el mundo despues de aplicar el paso de su estado
  where
    m' = case estadoM m of
           Jugando    -> pasoJugando dt m
           PierdeVida -> pasoPierdeVida m
           _          -> m                 -- GameOver y NivelCompletado: nada


-- Espera 3 segundos tras perder una vida y luego hace reaparecer al jugador.
pasoPierdeVida :: Mundo -> Mundo
pasoPierdeVida m = case esperaM m of
  Just t0 
    | tiempoM m - t0 >= 3 -> m { jugadorM = reaparecer posInicial (jugadorM m), estadoM  = Jugando, esperaM  = Nothing }
  _                             -> m

-- Un paso de juego: gravedad, movimiento, enemigos, choques, caída y estado nuevo.
pasoJugando :: Float -> Mundo -> Mundo
pasoJugando dt m = m { jugadorM = j4, enemigosM = es2, estadoM = estado, esperaM = espera }
  where
    t             = tiempoM m
    j1            = aplicarGravedad dt (jugadorM m)
    j2            = moverYResolver dt j1 (plataformasM m)
    es1           = Map.map (animar dt) (enemigosM m)
    (j3, es2, dañoEnemigo) = resolverColisionEnemigos t j2 es1
    (j4, cayo)
      | dañoEnemigo = (j3, False)
      | otherwise   = resolverCaida j3
    perdioVida    = dañoEnemigo || cayo
    estado
      | vidas j4 <= 0           = GameOver
      | perdioVida              = PierdeVida
      | tocaMeta j4 (metasM m)  = NivelCompletado
      | otherwise               = Jugando
    espera
      | estado == PierdeVida = Just t
      | otherwise            = esperaM m



