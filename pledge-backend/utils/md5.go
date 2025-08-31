package utils

import (
	"crypto/md5"
	"encoding/hex"
)
// 对字符串进行md5加密
func Md5(s string) string {
	h := md5.New()			// 创建一个新的MD5哈希器
	h.Write([]byte(s))		// 将输入字符串转换为字节切片，并写入哈希器
	cipher := h.Sum(nil)	// 计算哈希值，返回一个字节切片
	return hex.EncodeToString(cipher)	// 将字节切片转换为十六进制字符串
}