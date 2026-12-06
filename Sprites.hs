module Sprites
  ( Sprites(..)
  , nombreFrame
  , cargarImagen
  , cargarSecuencia
  , cargarSprites
  , buscarFrames
  , elegirFrame
  ) where

import Codec.Picture (DynamicImage, Image(..), convertRGBA8, readImage)
import Control.Exception (SomeException, try)
import qualified Data.Map as Map
import qualified Data.Vector.Storable as V
import Graphics.Gloss (Picture, blank, scale, bitmapOfForeignPtr, BitmapFormat(..), RowOrder(..), PixelFormat(..))

import Jugador (dimensionesJugador)
import Nivel (NivelData(..))
import Tipos (Accion(..))

data Sprites = Sprites
  { acciones :: Map.Map String (Map.Map Accion [Picture])   -- entidad -> acción -> fotogramas
  , plataforma, fondo, meta :: [Picture] } deriving (Eq, Show)

-- Nombre del fotograma n: prefijo ++ número con 3 cifras ++ ".png".
nombreFrame :: FilePath -> Int -> FilePath
nombreFrame prefijo n = prefijo ++ replicate (3 - length s) '0' ++ s ++ ".png"
  where
    s = show n

-- Carga una imagen escalada al tamaño dado; Nothing si no existe o no es válida.
-- readImage ya devuelve Left si falla, pero envolvemos en try por si lanza alguna excepción.
cargarImagen :: FilePath -> Float -> Float -> IO (Maybe Picture)
cargarImagen ruta ancho alto = do
    r <- try (readImage ruta) :: IO (Either SomeException (Either String DynamicImage))
    return $ case r of
        Right (Right dyn) -> imagenAPicture (convertRGBA8 dyn)
        _                 -> Nothing
  where
    imagenAPicture img
        | w <= 0 || h <= 0 = Nothing
        | otherwise        = Just (scale (ancho / fromIntegral w) (alto / fromIntegral h) bmp)
      where
        w        = imageWidth img
        h        = imageHeight img
        (ptr, _) = V.unsafeToForeignPtr0 (imageData img)
        bmp      = bitmapOfForeignPtr w h (BitmapFormat TopToBottom PxRGBA) ptr True

-- Carga prefijo001.png, prefijo002.png... hasta que falte uno.
cargarSecuencia :: FilePath -> Float -> Float -> IO [Picture]
cargarSecuencia prefijo ancho alto = desde 1
  where
    desde n = do
        mp <- cargarImagen (nombreFrame prefijo n) ancho alto
        case mp of
            Nothing -> return []
            Just p  -> (p :) <$> desde (n + 1)

-- Carga todos los sprites del nivel n: jugador, plataforma, fondos, meta y enemigos.
cargarSprites :: Int -> NivelData -> IO Sprites
cargarSprites n nd = do
    jug  <- mapM cargarAccionJugador accionesJugador
    enes <- mapM cargarEnemigo (tiposEnemigo nd)
    plat <- cargarSecuencia (base ++ "platform/platform") 160 60
    fons <- cargarSecuencia (base ++ "background/back") 1000 600
    mets <- cargarSecuencia (base ++ "meta/meta") 100 60
    return Sprites
        { acciones   = Map.fromList (("jugador", Map.fromList jug) : enes)
        , plataforma = plat
        , fondo      = fons
        , meta       = mets
        }
  where
    base = "levels/" ++ show n ++ "/sprites/"
    cargarAccionJugador (acc, carpeta, prefijo) = do
        let (w, h) = dimensionesJugador acc
        fs <- cargarSecuencia ("sprites/player/" ++ carpeta ++ "/" ++ prefijo) w h
        return (acc, fs)
    cargarEnemigo t = do
        fs <- cargarSecuencia (base ++ "enemies/" ++ t ++ "/caminar/" ++ t) 100 100
        return (t, Map.singleton Caminar fs)

-- Acción del jugador, carpeta y prefijo de sus fotogramas.
accionesJugador :: [(Accion, FilePath, String)]
accionesJugador =
    [ (Caminar,        "walk",      "walk")
    , (Parado,         "stop",      "stop")
    , (SaltarSubiendo, "jump_up",   "jump")
    , (SaltarCayendo,  "jump_down", "jump")
    , (Agachar,        "crouch",    "crouch")
    ]

-- Fotogramas de una entidad en una acción, o [] si no existen.
buscarFrames :: String -> Accion -> Sprites -> [Picture]
buscarFrames clave accion s =
    Map.findWithDefault [] accion (Map.findWithDefault Map.empty clave (acciones s))

-- Fotograma floor fase de la lista, cíclicamente; blank si la lista es vacía.
elegirFrame :: Float -> [Picture] -> Picture
elegirFrame _ [] = blank
elegirFrame fase fs = fs !! (floor fase `mod` length fs)
