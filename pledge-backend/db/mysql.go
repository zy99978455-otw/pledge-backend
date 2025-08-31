package db

import (
	"fmt"
	"pledge-backend/config"
	"pledge-backend/log"
	"time"

	"gorm.io/driver/mysql"
	"gorm.io/gorm"
	"gorm.io/gorm/schema"
)


func InitMysql() {
	mysqlConf := config.Config.Mysql
	log.Logger.Info("Init Mysql")
	dsn := fmt.Sprintf("%s:%s@tcp(%s:%s)/%s?charset=utf8mb4&parseTime=True&loc=Local",
		mysqlConf.UserName,
		mysqlConf.PassWord,
		mysqlConf.Address,
		mysqlConf.Port,
		mysqlConf.DbName,
	)
	db, err := gorm.Open(mysql.New(mysql.Config{
		DSN:                       dsn,
		DefaultStringSize:         256,   //默认string类型长度为 256
		DisableDatetimePrecision:  true,  //禁用datetime精度（兼容Mysql 5.6以下）
		DontSupportRenameIndex:    true,  //旧版本不支持 rename index, 使用删除再建方式
		DontSupportRenameColumn:   true,  //旧版本不支持 rename
		SkipInitializeWithVersion: false, //Gorm会自动检测当前Mysql版本，决定是否禁用某些特性
	}), &gorm.Config{
		NamingStrategy: schema.NamingStrategy{
			SingularTable: true, //表名与结构体名保持一致（不用复数）
		},
		SkipDefaultTransaction: true, //提升性能，不自动包事务
	})
	if err != nil {
		//Sprintf-格式化内容并返回字符串（不会打印）
		//mysql connection error ==> 提示信息前缀
		//%+v：在打印 结构体类型 的时候，会额外包含字段名，效果更详细
		log.Logger.Panic(fmt.Sprintf("mysql connection err ==> %+v", err))
	}

	// 钩子函数
	_ = db.Callback().Create().After("gorm:after_create").Register("after_create", After)
	_ = db.Callback().Query().After("gorm:after_query").Register("after_query", After)
	_ = db.Callback().Update().After("gorm:after_update").Register("after_update", After)
	_ = db.Callback().Delete().After("gorm:after_delete").Register("after_delete", After)
	_ = db.Callback().Row().After("gorm:row").Register("after_row", After)
	_ = db.Callback().Raw().After("gorm:raw").Register("after_raw", After)

	// 自动迁移为给定模型运行自动迁移， 只会添加缺失的字段， 不会删除/更改当前数据
	// db.AutoMigrate(&TestTable{})

	sqlDB, err := db.DB()
	if err != nil {
		log.Logger.Error("db.DB() err:" + err.Error())
	}

	//控制并发性能 + 避免资源浪费 + 保持连接活性。
	sqlDB.SetMaxIdleConns(mysqlConf.MaxIdleConns)                                //设置最大空闲连接数
	sqlDB.SetMaxOpenConns(mysqlConf.MaxOpenConns)                                //设置连接池中最多打开的连接数（并发数上线）
	sqlDB.SetConnMaxLifetime(time.Duration(mysqlConf.MaxLifeTime) * time.Second) //设置连接的最大生命周期，超时后会重连
	Mysql = db
}


func After(db *gorm.DB) {
	db.Dialector.Explain(db.Statement.SQL.String(), db.Statement.Vars...)
}
