-- Menú de consola: nueva partida, continuar, ranking, resumen del nivel 1 y salir.
module Menu
  ( menu
  ) where

import Graphics.Gloss.Interface.IO.Game (Display(..), playIO, white)
import Text.Read (readMaybe)

import Juego (cargarFase, actualizarFrameIO)
import Mundo (Mundo, manejarEvento)
import Partida (Partida(..), Entrada(..))
import Provisional (rutaNivel, ficheroPartida, ficheroLeaderboard, cargarPartida, leerLeaderboard, resumenNivel)
import Render (dibujarMundo)

-- Ventana de 800x600 en la que se juega.
ventana :: Display
ventana = InWindow "Super Mario Haskell" (800, 600) (100, 100)

-- Muestra el menú, lee una opción y la ejecuta; vuelve al menú salvo al jugar o salir.
menu :: IO ()
menu = do
  putStrLn ""
  putStrLn "===== SUPER MARIO HASKELL ====="
  putStrLn "1. Nueva partida"
  putStrLn "2. Continuar la partida guardada"
  putStrLn "3. Ver el ranking"
  putStrLn "4. Resumen del nivel 1"
  putStrLn "5. Salir"
  putStr "Opción: "
  op <- getLine
  case readMaybe op :: Maybe Int of
    Just 1 -> nuevaPartida
    Just 2 -> continuarPartida
    Just 3 -> verRanking >> menu
    Just 4 -> resumenNivel (rutaNivel 1) >> menu
    Just 5 -> putStrLn "¡Hasta pronto!"
    _      -> putStrLn "Opción no válida" >> menu

-- Pide un nombre no vacío y sin ';' (el ';' separa los campos del ranking).
pedirNombre :: IO String
pedirNombre = do
  putStr "Tu nombre: "
  nombre <- getLine
  if null nombre || ';' `elem` nombre
     then do
       putStrLn "El nombre no puede estar vacío ni contener ';'"
       pedirNombre
     else return nombre

-- Empieza en el nivel 1 con 3 vidas y 0 puntos.
nuevaPartida :: IO ()
nuevaPartida = do
  nombre <- pedirNombre
  empezar nombre 1 3 0

-- Carga la partida guardada y sigue desde ese nivel con sus vidas y puntos.
continuarPartida :: IO ()
continuarPartida = do
  mp <- cargarPartida ficheroPartida
  case mp of
    Nothing -> do
      putStrLn "No hay ninguna partida guardada"
      menu
    Just p -> do
      nombre <- pedirNombre
      empezar nombre (nivelGuardado p) (vidasGuardadas p) (puntuacionGuardada p)

-- Escribe la tabla de puntuaciones.
verRanking :: IO ()
verRanking = do
  es <- leerLeaderboard ficheroLeaderboard
  if null es
     then putStrLn "Todavía no hay puntuaciones"
     else mapM_ putStrLn [show i ++ ". " ++ nombreJugador e ++ ": " ++ show (puntos e) | (i, e) <- zip [1 :: Int ..] es]

-- Carga el nivel n y abre la ventana del juego, o avisa del error y vuelve al menú.
empezar :: String -> Int -> Int -> Int -> IO ()
empezar nombre n v p = do
  r <- cargarFase n v p
  case r of
    Left err -> do
      putStrLn ("No se pudo cargar el nivel: " ++ show err)
      menu
    Right m0 -> jugar nombre m0

-- Abre la ventana con playIO a 60 fotogramas por segundo.
jugar :: String -> Mundo -> IO ()
jugar nombre m0 =
  playIO ventana white 60 m0
         (\m -> return (dibujarMundo m))
         (\e m -> return (manejarEvento e m))
         (actualizarFrameIO nombre)