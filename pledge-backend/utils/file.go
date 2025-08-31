package utils

import (
	"errors"
	"os"
	"path/filepath"
)

func IsDir(path string) bool {
	s, err := os.Stat(path) // 获取路径信息
	if err != nil {
		return false
	}
	return s.IsDir() // 判断是否是目录
}

func IsFile(path string) bool {
	info, err := os.Stat(path)
	if err != nil {
		return false	//路径不存在或访问失败
	}
	return !info.IsDir() // 判断是否是文件
}

func MkDir(dir string) error {
	// 获取当前程序的绝对路径（作为根目录）
	rootDir, err := filepath.Abs("./")
	if err != nil {
		return errors.New("获取根目录失败，" + err.Error())
	}
	// 拼接完整路径： 当前路径 + 子目录
	dir = rootDir + "/" + dir

	// 检查目录是否存在
	_, err = os.Stat(dir)
	if os.IsNotExist(err) {
		// 不存在则创建目录
		err = os.MkdirAll(dir, os.ModePerm)
		if err != nil {
			return err
		}
	}
	return nil
}