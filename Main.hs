-- Punto de entrada: prepara la consola y muestra el menú.
module Main (main) where

import System.IO (BufferMode(..), hSetBuffering, stdout)

import Menu (menu)

-- Sin búfer en la salida, para que las preguntas del menú salgan antes de leer.
main :: IO ()
main = do
  hSetBuffering stdout NoBuffering
  menu