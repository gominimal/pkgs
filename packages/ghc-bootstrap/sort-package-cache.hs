-- Rewrite a ghc-pkg package.cache with its units in sorted .conf file-name order.
--
-- `ghc-pkg recache` (9.8) serializes the units in the order the directory listing
-- returns the .conf files, and that order depends on the filesystem, so the same
-- install gives a different package.cache on a filesystem with a different
-- directory order. The bindist's ghc-pkg is prebuilt and cannot be patched the way
-- the `ghc` package patches its own, so this reorders the cache it wrote instead.
-- The result is byte-for-byte what ghc-pkg writes when the listing is sorted:
-- every record is decoded and re-encoded with ghc-boot's own reader and writer,
-- and only the order of the records changes.
module Main (main) where

import Control.Monad (unless)
import qualified Data.ByteString.Char8 as BS
import Data.List (isSuffixOf, sort, sortOn)
import Distribution.InstalledPackageInfo (InstalledPackageInfo, installedUnitId)
import Distribution.Types.UnitId (unUnitId)
import GHC.Unit.Database
import System.Directory (listDirectory)
import System.Environment (getArgs)
import System.Exit (die)
import System.FilePath ((</>))

main :: IO ()
main = do
  args <- getArgs
  dir <- case args of
    [d] -> pure d
    _ -> die "usage: sort-package-cache <package.conf.d>"
  let cache = dir </> "package.cache"
  -- The cache holds two lists of the same units in the same order: the part ghc
  -- reads and the part ghc-pkg reads.
  ghcPart <- readPackageDbForGhc cache
  (pkgPart, _) <- readPackageDbForGhcPkg cache DbOpenReadOnly
  let cabalIds = map (unUnitId . installedUnitId) (pkgPart :: [InstalledPackageInfo])
      ghcIds = map (BS.unpack . unitId) ghcPart
      confName i = i ++ ".conf"
  unless (cabalIds == ghcIds) $
    die (cache ++ ": the ghc and ghc-pkg parts list different units")
  -- ghc-pkg names each file <unit-id>.conf, so sorting by that name is sorting
  -- the directory listing ghc-pkg read.
  confs <- sort . filter (".conf" `isSuffixOf`) <$> listDirectory dir
  unless (sort (map confName ghcIds) == confs) $
    die (cache ++ ": its units do not match the <unit-id>.conf files in " ++ dir)
  let sorted = sortOn (confName . fst) (zip ghcIds (zip ghcPart pkgPart))
  writePackageDb cache (map (fst . snd) sorted) (map (snd . snd) sorted)
  putStrLn (cache ++ ": " ++ show (length sorted) ++ " units rewritten in sorted order")
