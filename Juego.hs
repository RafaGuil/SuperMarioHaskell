-- Carga de fases y paso de cada fotograma con entrada/salida.
module Juego
  ( cargarFase
  --, actualizarFrameIO
  ) where

import Jugador (vidas, puntuacion)
import Mundo (Mundo(..), construirMundo, actualizarMundo)
import Nivel (ErrorNivel(..))
import Partida (Partida(..), Entrada(..))
import Provisional (rutaNivel, cargarNivel, cargarSprites, guardarPartida, ficheroPartida,
                    registrarPuntuacion, ficheroLeaderboard)
import Tipos (EstadoJuego(..))



cargarFase :: Int -> Int -> Int -> IO (Either ErrorNivel Mundo)
cargarFase n v p = do
  r <- cargarNivel (rutaNivel n)                     
  case r of
    Left err -> return (Left err)    
    Right nd -> do                                    
      ss <- cargarSprites n nd                                       
      return (Right (construirMundo n nd v p ss))                                    