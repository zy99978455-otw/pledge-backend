package utils
/*
	字符串处理工具
	数据转换：字符串与整数之间的相互转换（IntToString, StringToInt, int64ToString）。
	数组操作：检查字符串是否在列表中（IsContain）以及将动态类型数组转为字符串数组（InterfaceArrayToStringArray）。
	JSON 处理：结构体与 JSON 字符串的序列化和反序列化（StructToJsonString, JsonStringToStruct）。
	唯一 ID 生成：基于时间戳、发送者 ID 和随机数生成消息 ID（GetMsgID）。
*/

import (
	"encoding/json"
	"strconv"
	"math/rand"
)

/*	
	功能：将整数转换为字符串
	用途：将整数转换为字符串，用于日志记录、错误信息等场景
*/
func IntToString(i int) string {
	return strconv.FormatInt(int64(i), 10)
}

/*	
	功能：将字符串转换为整数
	用途：将字符串转换为整数，用于日志记录、错误信息等场景
*/
func StringToInt(i string) int {
	j, _ := strconv.Atoi(i)
	return j
}

/*	
	功能：判断字符串是否在列表中
	用途：判断字符串是否在列表中，用于日志记录、错误信息等场景
*/
func IsContain(target string, list []string) bool {
	for _, element := range list {
		if target == element {
			return true
		}
	}
	return false
}

/*	
	功能：将动态类型数组转为字符串切片
	用途：将动态类型数组转为字符串切片，用于日志记录、错误信息等场景
*/
func InterfaceArrayToStringArray(data []interface{}) (i []string) {
	for _, param := range data {
		i = append(i, param.(string))
	}
	return i
}


/*	
	功能：将结构体转换为JSON字符串
	用途：将结构体转换为JSON字符串，用于日志记录、错误信息等场景
*/
func StructToJsonString(data interface{}) string {
	dataType, _ := json.Marshal(data)
	dataString := string(dataType)
	return dataString
}

/*	
	功能：将JSON字符串转换为结构体
	用途：将JSON字符串转换为结构体，用于日志记录、错误信息等场景
*/
func JsonStringToStruc(s string, args interface{}) error {
	err := json.Unmarshal([]byte(s), args)
	return err
}

/*	
	功能：生成消息ID
	用途：生成消息ID，用于日志记录、错误信息等场景
*/
func GetMsgID(sendID string) string {
	t := int64ToString(GetCurrentTimestampByNano())
	return Md5(t + sendID + int64ToString(rand.Int63n(GetCurrentTimestampByNano())))
}

/*	
	功能：将int64转换为字符串
	用途：将int64转换为字符串，用于日志记录、错误信息等场景
*/
func int64ToString(i int64) string {
	return strconv.FormatInt(i, 10)
}

