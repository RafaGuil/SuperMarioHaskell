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


{-
n = nº del nivel
v = vidas de inicio
p = puntos de inicio
r = resultado de cargar el nivel (error o nivel)
err = el error
nd = los datos del nivel (mapa, fondos, enemigos ...)
ss = Los sprites (las imagenes)
-}


cargarFase :: Int -> Int -> Int -> IO (Either ErrorNivel Mundo)
cargarFase n v p = do
  r <- cargarNivel (rutaNivel n)                     
  case r of
    Left err -> return (Left err)    
    Right nd -> do                                    
      ss <- cargarSprites n nd                                       
      return (Right (construirMundo n nd v p ss))      




{-
nombre = nombre del jugador (ranking)
dt = segundos desde el fotograma anterior
m0 = El mundo antes de este fotograma
-}

-- Un fotograma: avanza el mundo y, si se acaba el nivel o la partida, pasa de nivel o anota la puntuación.
actualizarFrameIO :: String -> Float -> Mundo -> IO Mundo
actualizarFrameIO nombre dt m0 =
  case estadoM m of
    NivelCompletado | not (registradaM m) -> siguienteNivel
    GameOver        | not (registradaM m) -> registrar
    _                                     -> return m
  where
    m = actualizarMundo dt m0
    v = vidas (jugadorM m)
    p = puntuacion (jugadorM m)
    n = nivelNum m + 1

    siguienteNivel = do
      r <- cargarFase n v p
      case r of
        Right m2 -> do
          guardarPartida ficheroPartida (Partida n v p)
          return m2
        Left (ErrorFichero _) -> do  -- no existe fichero, no hay mas niveles, completado
          putStrLn "¡Has completado todos los niveles!"
          registrar
        Left err -> do
          putStrLn ("Error al cargar el nivel " ++ show n ++ ": " ++ show err)
          registrar

    registrar = do
      _ <- registrarPuntuacion ficheroLeaderboard (Entrada nombre p) -- no la necesitamos
      return m { registradaM = True } -- devuelve el mundo ya registrado (para el case de registradaM m es True)
