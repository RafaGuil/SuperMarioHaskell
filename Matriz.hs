module Matriz
  ( Pos
  , Matriz
  , gridAMatriz
  , matrizAGrid
  , dimensiones
  , celdaEn
  , vecinos
  , posicionesDe
  , conteoPorFila
  , distancias
  , metaAlcanzable
  , posicionMundo
  ) where

import Data.Array
import qualified Data.Map as M

import qualified Cola as C
import Tipos (Celda(..), Grid, Vector2, esSolido, esMeta, anchoBaldosa, altoBaldosa, yBaseNivel, parsearGrid)

type Pos    = (Int, Int)            -- (fila, columna); la esquina superior izquierda es (0,0)
type Matriz = Array Pos Celda

-- Convierte un grid en una matriz
gridAMatriz :: Grid -> Matriz
gridAMatriz g = listArray ((0,0),(f-1,c-1)) (concatMap completar g) -- Se usa los limites del enunciado
  where
    f = length g -- Numero de listas del grid
    c = maximum (0 : map length g) -- Longitud de la lista más grande
    completar fila = take c (fila ++ repeat Vacio) -- Rellena con Vacio hasta medir c

-- Convierte una matriz a grid
matrizAGrid :: Matriz -> Grid
matrizAGrid m = [[ m ! (i, j) | j <- [c0 .. c1] ] | i <- [f0 .. f1]] -- Se mete en una lista lo que hay en (0,0), luego en (0,1)...
  where 
    ((f0, c0), (f1, c1)) = bounds m -- bounds m devuelve esto: ((filaInicial, colInicial), (filaFinal, colFinal))

-- Dimensiones de la matriz
dimensiones :: Matriz -> (Int, Int)
dimensiones m = (f1+1, c1+1)
  where
    ((_, _), (f1, c1)) = bounds m -- bounds m devuelve esto: ((filaInicial, colInicial), (filaFinal, colFinal))

-- Celda en tal posicion
celdaEn :: Matriz -> Pos -> Maybe Celda
celdaEn m p
  | inRange (bounds m) p = Just (m ! p)
  | otherwise            = Nothing

-- Se miran los vecinos que no son solidos
vecinos :: Matriz -> Pos -> [Pos]
vecinos m (i, j) = filter libre [(i - 1, j), (i + 1, j), (i, j - 1), (i, j + 1)]
  where libre p = inRange (bounds m) p && not (esSolido (m ! p))

-- Posiciones de las celdas que cumplen una propiedad
posicionesDe :: (Celda -> Bool) -> Matriz -> [Pos]
posicionesDe prop m = [ p | (p, c) <- assocs m, prop c ] -- Si cumple prop c, se hace la tupla con (posicion, tipoCelda) y se devuelve la posicion (fila, columna) 

-- Número de celdas sólidas de cada fila.
conteoPorFila :: Matriz -> Array Int Int
conteoPorFila m = accumArray (+) 0 (f0, f1) [ (i, 1) | ((i, _), c) <- assocs m, esSolido c ] -- Se devuelve una lista de tuplas con (Fila, num solidos)
  where ((f0, _), (f1, _)) = bounds m

distancias :: Matriz -> Pos -> M.Map Pos Int
distancias m origen
  | (not (inRange (bounds m) origen)) || esSolido (m ! origen) = M.empty -- Si el origen esta fuera o es solido, se devuelve vacio
  | otherwise = bfs (C.inserta origen C.vacia) (M.singleton origen 0) -- Llamamos a bfs con el origen en la cola y el diccionario donde acumularemos
    where                                       -- M.singleton nos da aqui: [((origen),0)]
      -- Visita la primera casilla de la cola y apunta sus vecinos no visitados
      bfs :: C.Cola Pos -> M.Map Pos Int -> M.Map Pos Int
      bfs cola ac
        | C.esVacia cola = ac         -- Caso base: Si la cola está vacia, devolvemos el ac
        | otherwise = bfs cola' ac'   -- Recursivo: Calculamos la nueva cola y el nuevo ac
          where
            p      = C.primero cola -- El primero de la cola
            d      = M.findWithDefault 0 p ac -- Distancia de la casilla p (La primera de la cola)
            nuevos = [ v | v <- vecinos m p, M.notMember v ac ] -- Se calculan los vecinos que no estan en el ac
            cola'  = foldl (flip C.inserta) (C.resto cola) nuevos -- Se quita p de la cola y se añaden los nuevos al final
            ac'  = M.union ac (M.fromList [ (v, d + 1) | v <- nuevos ]) -- Se añaden los nuevos al ac con distancia d+1

-- Se mete en una lista todas las posiciones p alcanzables de la matriz m y se ve si alguna es la meta
metaAlcanzable :: Matriz -> Pos -> Bool
metaAlcanzable m origen = any esMeta [m ! p | p <- M.keys (distancias m origen)] 

-- Convierte una posicion del mapa en coordenadas
posicionMundo :: Matriz -> Pos -> Vector2
posicionMundo m (i,j) = (fromIntegral j * anchoBaldosa, fromIntegral (filas - 1 - i) * altoBaldosa + yBaseNivel) -- Tal y como viene en el enunciado
  where
    (filas, columnas) = dimensiones m