package utils

import (
	"time"
	// "github.com/dgrijalva/jwt-go"  废弃
	"github.com/golang-jwt/jwt/v4"
	"pledge-backend/config"
	// "errors"
)
// JWT结构：header.payload.signature
// CreateToken 生成JWT
func CreateToken(username string) (string, error) {
	// 设置过期时间（从配置读取）
	expireSeconds := config.Config.Jwt.ExpireTime
	expireAt := time.Now().Add(time.Second * time.Duration(expireSeconds)).Unix() //过期的时间点（now + 30days）

	// 构造claims(token的内容部分，即Payload)
	claims := jwt.MapClaims {
		"username": username,
		"exp":      expireAt,
	}

	// 创建token
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)		// 已经隐式生成了header

	// 签名token
	signedToken, err := token.SignedString([]byte(config.Config.Jwt.SecretKey))		//jwt包的SignedString方法，要求字节切片[]byte 类型的密钥
	if err != nil {
		return "", err
	}
	return signedToken, nil		// header.payload.signature格式
}

// 从token中提取username，为了识别是谁发起的请求
func ParseToken(token string, secret string) (string, error) {
	claim, err := jwt.Parse(token, func(token *jwt.Token) (interface{}, error) {
		return []byte(secret), nil
	})
	if err != nil {
		return "", err 
	}
	return claim.Claims.(jwt.MapClaims)["username"].(string), nil
}