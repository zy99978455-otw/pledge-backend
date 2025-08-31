package config

import (
	"github.com/BurntSushi/toml"
	"path"
	"path/filepath"
	"runtime"
)

func Init() {
	currentPath := getCurrentAbPathByCaller()
	tomlFile, err := filepath.Abs(currentPath + "/configV21.toml")

	if err != nil {
		panic("read toml file err: " + err.Error())
		return
	}
	
	if _, err := toml.DecodeFile(tomlFile, &Config); err != nil {
		panic("decode toml file err:" + err.Error())
		return
	}
}

func getCurrentAbPathByCaller() string {
	var abPath string
	_, filename, _, ok := runtime.Caller(0)
	if ok {
		abPath = path.Dir(filename)
	}
	return abPath
}