module Nivel
    ( -- * Tipos de un nivel
      ErrorNivel(..)
    , DatosEnemigo(..)
    , NivelData(..)
      -- * Utilidades de texto (Subtarea 4, reutilizadas por Partida)
    , splitOn
    , buscarClave
      -- * Interpretación y validación (Subtarea 5)
    , parsearEnemigo
    , parsearFichero
    , validarNivel
    , parsearNivelCompleto
      -- * Del mapa a los objetos (Subtarea 6A)
    , tamCelda
    , posicionCelda
    , gridAPlataformas
    , metasDesdeGrid
    , metasDesdeMatriz
    , enemigosDesdeMatriz
      -- * Bonus
    , parsearNiveles
    , todasLasPosiciones
    ) where
-- No se exportan las auxiliares separar, buscarOError, leerFondos ni celdasConPosicion.

import Data.Array (assocs, elems)
import Data.List (stripPrefix)
import qualified Data.Map as Map
import Text.Read (readMaybe)

import Matriz (Matriz, gridAMatriz, posicionesDe, posicionMundo)
import Objeto (Enemigo(..), Meta(..), Plataforma(..))
import Tipos (BoundingBox, Celda(..), Grid, Vector2, esMeta, esSolido, parsearGrid, anchoBaldosa, altoBaldosa)

-- Errores posibles al interpretar un nivel (dado en el enunciado).
data ErrorNivel
  = FormatoInvalido String
  | NivelSinMeta
  | NivelConVariasMetas Int
  | EnemigoDesconocido String
  | ErrorFichero String
  deriving (Eq, Show)

-- Lo declarado en la cabecera.
data DatosEnemigo = DatosEnemigo
  { idDatos      :: String
  , tipoSprite   :: String
  , periodoDatos :: Int
  , mortal       :: Bool
  , tamEnemigo   :: Vector2
  , offsetCaja   :: BoundingBox
  , patronDatos  :: [Vector2]
  } deriving (Eq, Show)

-- Datos de un nivel ya interpretado (dado en el enunciado).
data NivelData = NivelData
  { nombreNivel :: String
  , fondos      :: [Int]
  , matrizNivel :: Matriz
  , metaOffset  :: Vector2
  , enemigosData :: Map.Map String DatosEnemigo
  , tiposEnemigo :: [String]
  } deriving (Eq, Show)

--------------------------------------------------------------------------------------------------------------------------
-- Utilidades de texto (Subtarea 4)

-- Divide una cadena utilizando un carácter separador dado.
splitOn :: Char -> String -> [String]
splitOn c s = case break (== c) s of
  (a, [])  -> [a]
  (a, _:b) -> a : splitOn c b

-- Busca la clave y devuelve el resto de la primera línea que encaje usando stripPrefix.
buscarClave :: String -> [String] -> Maybe String
buscarClave _ [] = Nothing
buscarClave clave (x:xs) = case stripPrefix clave x of
    Just resto -> Just resto
    Nothing    -> buscarClave clave xs

--------------------------------------------------------------------------------------------------------------------------
-- Subtarea 5
-- 1. Separar la cabecera del mapa por la linea "---" o da error
separar :: [String] -> Either ErrorNivel ([String], [String])
separar lineas = case break (== "---") lineas of
    (_, []) -> Left (FormatoInvalido "falta el separador '---'") -- devuelve lista vacia es que falta el separador
    (_, [_]) -> Left (FormatoInvalido "No hay mapa tras el separador ...") -- [_] solo hay un elemento en la lista que es el separador pero sin mapa
    (cabecera, _ : mapa) -> Right (cabecera, mapa) -- tenemos la priemra lista (cabecera) y la segunda que esta abierta _ primer elemento y el mapa

{-
buscarClave devuelve Maybe y parsearFichero Either. Creo funcion aux. para convertir Maybe en Either
-}

-- 2. Busca una clave en la cabecera y si no esta devuelve el error de formato
buscarOError :: String -> [String] -> Either ErrorNivel String
buscarOError clave cabecera = case buscarClave clave cabecera of
    Just valor -> Right valor
    Nothing -> Left (FormatoInvalido ("falta la clave '" ++ clave ++ "'"))

-- 3. buscaOError para "FONDOS: " devuelve el texto "1,2,3" pero NivelData pide una lista de Integer [1,2,3], hay que tranformarlo
leerFondos :: String -> Either ErrorNivel [Int]
leerFondos texto = case mapM readMaybe (splitOn ',' texto) of
    Just ns -> Right ns
    Nothing -> Left (FormatoInvalido "FONDOS contiene valores no numericos")

-- Interpreta un fichero de nivel y comprueba que tiene exactamente una meta
parsearNivelCompleto :: [String] -> Either ErrorNivel NivelData
parsearNivelCompleto lineas = parsearFichero lineas >>= validarNivel

--------------------------------------------------------------------------------------------------------------------------
-- Subtarea 6A: del mapa a los objetos

-- Lado (en unidades del mundo) de cada celda cuadrada del mapa.
tamCelda :: Float
tamCelda = 40

-- Esquina inferior izquierda de la celda (fila i desde arriba, columna j) en un mapa de 'total' filas.
posicionCelda :: Int -> Int -> Int -> Vector2
posicionCelda total i j = (fromIntegral j * tamCelda, fromIntegral (total - 1 - i) * tamCelda)

-- Cada celda del mapa junto con la esquina de su posición en el mundo (auxiliar, no se exporta).
celdasConPosicion :: Grid -> [(Vector2, Celda)]
celdasConPosicion g =
  [ (posicionCelda (length g) i j, c) | (i, fila) <- zip [0 ..] g, (j, c) <- zip [0 ..] fila ]


-- Una meta en la esquina de cada celda META del mapa.
metasDesdeGrid :: Grid -> [Meta]
metasDesdeGrid g = [ Meta esquina | (esquina, META) <- celdasConPosicion g ]

--------------------------------------------------------------------------------------------------------------------------
-- Bonus

-- Interpreta y valida una lista de niveles devolviendo todos o el primer error
parsearNiveles :: [[String]] -> Either ErrorNivel [NivelData]
parsearNiveles ficheros = traverse parsearNivelCompleto ficheros -- traverse y mapM hacen lo mismo

-- Todas las posiciones (fila, columna) de una rejilla rectangular, en orden de filas.
todasLasPosiciones :: Grid -> [(Int, Int)]
todasLasPosiciones []         = []
todasLasPosiciones g@(fila:_) = (,) <$> [0 .. length g - 1] <*> [0 .. length fila - 1]  -- fila <*> columna


--------------------------------------------------------------------------------------------------------------------------
--------------------------------------------      Tarea 5      -----------------------------------------------------------
--------------------------------------------------------------------------------------------------------------------------
-- Subtarea 5
-- Se pasa un string con los datos y devuelve los datos del enemigo
parsearEnemigo :: String -> Maybe DatosEnemigo
parsearEnemigo s = do
  (ident, tipo, periodoTxt, mortalTxt) <- parseaCabecera c
  (tamTxt, resto) <- separarTupla tuplas
  (cajaTxt, patronTxt) <- separarTupla resto
  periodo <- readMaybe periodoTxt
  esMortal <- readMaybe mortalTxt
  tam <- readMaybe tamTxt
  caja <- readMaybe cajaTxt
  patron <- readMaybe patronTxt
  return (DatosEnemigo ident tipo periodo esMortal tam caja patron)
  where
    (c, tuplas) = break (== '(') s -- Corta el string en el primer '(' de la cadena

-- Las cuatro palabras de la cabecera del enemigo (Nothing si no son exactamente cuatro)
parseaCabecera :: String -> Maybe (String, String, String, String)
parseaCabecera s = case words s of
  [a, b, c, d] -> Just (a, b, c, d)
  _            -> Nothing

-- Se separa la primera tupla (hasta el primer ')') del resto de la cadena
separarTupla :: String -> Maybe (String, String)
separarTupla s = case break (== ')') s of
  (tupla, ')' : resto) -> Just (tupla ++ ")", resto)
  _                    -> Nothing


-- Se interpretan las líneas de un fichero de nivel (cabecera completa y mapa) o se devuelve el primer error
parsearFichero :: [String] -> Either ErrorNivel NivelData
parsearFichero lineas = do
  (lineasCabecera, mapa) <- separar lineas
  nombre      <- buscarOError "NOMBRE: " lineasCabecera
  textoFondos <- buscarOError "FONDOS: " lineasCabecera
  numeros     <- leerFondos textoFondos
  textoOffset <- buscarOError "META OFFSET: " lineasCabecera
  offset      <- leerOffset textoOffset
  textoTipos  <- buscarOError "TIPOS DE ENEMIGO:" lineasCabecera
  enemigos    <- leerEnemigos 1 lineasCabecera
  return (NivelData nombre numeros (gridAMatriz (parsearGrid (quitarBlancas mapa))) offset
                    (Map.fromList [ (idDatos e, e) | e <- enemigos ]) (leerTipos textoTipos))

-- Se lee "x, y" como un vector; si no son dos números, se da el error de META OFFSET
leerOffset :: String -> Either ErrorNivel Vector2
leerOffset texto = case mapM readMaybe (splitOn ',' texto) of
  Just [x, y] -> Right (x, y)
  _           -> Left (FormatoInvalido "META OFFSET no valido")

-- Los tipos de enemigo separados por comas, sin espacios
leerTipos :: String -> [String]
leerTipos texto = [ t | parte <- splitOn ',' texto, t <- words parte ]

-- Se leen ENEMIGO k, ENEMIGO k+1... hasta que falte uno; se da error si alguno está mal formado
leerEnemigos :: Int -> [String] -> Either ErrorNivel [DatosEnemigo]
leerEnemigos k lineasCabecera = case buscarClave ("ENEMIGO " ++ show k ++ ": ") lineasCabecera of
  Nothing    -> Right []
  Just texto -> case parsearEnemigo texto of
    Nothing -> Left (FormatoInvalido ("ENEMIGO " ++ show k ++ " mal formado"))
    Just e  -> do
      resto <- leerEnemigos (k + 1) lineasCabecera
      return (e : resto)

-- Se quitan las líneas en blanco del final del mapa
quitarBlancas :: [String] -> [String]
quitarBlancas mapa = reverse (dropWhile esBlanca (reverse mapa))
  where esBlanca linea = null (words linea)


-- Se comprueba que hay exactamente una meta y que todos los enemigos del mapa están declarados
validarNivel :: NivelData -> Either ErrorNivel NivelData
validarNivel nivel
  | nMetas == 0 = Left NivelSinMeta
  | nMetas > 1  = Left (NivelConVariasMetas nMetas)
  | otherwise   = case desconocidos of
      (ident : _) -> Left (EnemigoDesconocido ident)
      []          -> Right nivel
  where
    celdas       = elems (matrizNivel nivel)
    nMetas       = length (filter esMeta celdas)
    desconocidos = [ ident | InicioEnemigo ident <- celdas, Map.notMember ident (enemigosData nivel) ]


-- Se crea una plataforma (x, y, anchoBaldosa, altoBaldosa) por cada celda sólida de la matriz
gridAPlataformas :: Matriz -> [Plataforma]
gridAPlataformas m = [ Plataforma (x, y, anchoBaldosa, altoBaldosa) | (x, y) <- map (posicionMundo m) (posicionesDe esSolido m) ]

-- Se crea una meta por cada celda META de la matriz, desplazada según el offset de la meta
metasDesdeMatriz :: Vector2 -> Matriz -> [Meta]
metasDesdeMatriz (xo, yo) m = [ Meta (x + anchoBaldosa / 2 + xo, y + yo) | (x, y) <- map (posicionMundo m) (posicionesDe esMeta m) ]


-- Se crea un enemigo por cada celda de inicio de un enemigo declarado, numerados desde 0 en el orden del mapa
enemigosDesdeMatriz :: Map.Map String DatosEnemigo -> Matriz -> Map.Map Int Enemigo
enemigosDesdeMatriz datos m = Map.fromList (zip [0 ..] enemigos)
  where
    enemigos = [ crearEnemigo (posicionMundo m p) (datos Map.! ident)
               | (p, InicioEnemigo ident) <- assocs m, Map.member ident datos ]

-- Se crea el enemigo a partir de sus datos y de la esquina (x, y) de su celda
crearEnemigo :: Vector2 -> DatosEnemigo -> Enemigo
crearEnemigo (x, y) d = Enemigo
  { idEnemigo    = idDatos d
  , posEnemigo   = (x + anchoBaldosa / 2, y + alto / 2)
  , velEnemigo   = velInicial
  , dimEnemigo   = tamEnemigo d
  , hitOffset    = offsetCaja d
  , patronMov    = patronDatos d
  , periodoMov   = periodoDatos d
  , contador     = 0
  , indicePatron = 0
  , tiempoMuerte = Nothing
  , puedeMorir   = mortal d
  }
  where
    (_, alto)  = tamEnemigo d
    velInicial = case patronDatos d of
      []      -> (0, 0)
      (v : _) -> v