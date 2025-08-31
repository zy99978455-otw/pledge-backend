package log

import (
	"os"
	"path"
	"runtime"

	"go.uber.org/zap" // 高性能日志库
	"go.uber.org/zap/zapcore" // zap的底层配置接口
	"gopkg.in/natefinch/lumberjack.v2" // 日志切割库
)

var Logger *zap.Logger
func init() {
	//zap 不支持文件归档，如果要支持文件按大小或者时间归档，需要使用lumberjack，lumberjack也是zap官方推荐的。
	//lumberjack 是第三方库，需要手动安装
	//go get gopkg.in/natefinch/lumberjack.v2
	//lumberjack 是第三方库，需要手动安装

	hook := lumberjack.Logger{
		Filename: getCurrentAbPathByCaller() + "/logs/log.log",
		MaxSize: 50,
		MaxAge: 7,
		MaxBackups: 20,
		Compress: true,
	}
	// 对日志格式进行统一化配置（标准化写法）
	encoderConfig := zapcore.EncoderConfig{
		TimeKey: "time",	// 日志中的时间字段名，如 {"time":"2025-07-12T10:00:00.000Z"}
		LevelKey: "level",	// 日志中的级别字段名，如 {"level":"info"}
		NameKey: "logger",	// 日志中的日志器字段名，如 {"logger":"myLogger"}
		CallerKey: "line",	// 日志中的行号字段名，如 {"line":"10"}
		MessageKey: "msg",	// 日志中的消息字段名,如{"msg":"this is a message"}
		StacktraceKey: "stacktrace",	// 日志中的堆栈信息字段名，如{"stacktrace":"stacktrace"}

		LineEnding: zapcore.DefaultLineEnding,	// 日志行结束符，如"\n"
		EncodeLevel: zapcore.LowercaseLevelEncoder,	// 日志级别编码器，如"info"
		EncodeTime: zapcore.ISO8601TimeEncoder,	// 时间编码器，如"2025-07-12T10:00:00.000Z"
		EncodeDuration: zapcore.SecondsDurationEncoder,	// 持续时间编码器，如"10000"
		EncodeCaller: zapcore.ShortCallerEncoder,	// 调用者编码器，如"10"
		EncodeName: zapcore.FullNameEncoder,	// 日志器名称编码器，如"myLogger"
	}

	// 设置日志级别
	atomicLevel := zap.NewAtomicLevel()	// 创建一个动态日志等级控制器，可以在运行时修改日志等级(比如从info 切换到 debug)
	atomicLevel.SetLevel(zap.InfoLevel)	// 设置默认日志级别为info

	core := zapcore.NewCore(
		zapcore.NewJSONEncoder(encoderConfig),	// 设置日志格式(JSON)
		zapcore.NewMultiWriteSyncer( //设置日志输出到多个地方
		zapcore.AddSync(os.Stdout),  // 控制台(终端)输出
		zapcore.AddSync(&hook),	 	 // 设置日志输出到文件(hook 是lumberjack的实例)
		),	
		atomicLevel,	// 控制最低输出的日志级别
	)

	// 开启开发模式，堆栈跟踪
	caller := zap.AddCaller()
	// 开启文件及行号
	development := zap.Development()
	// 设置初始化字段
	filed := zap.Fields(zap.String("serviceName", "pledge"))
	// 构造日志
	Logger = zap.New(core, caller, development, filed)
}

// 获取当前执行文件的绝对路径(go run)
func getCurrentAbPathByCaller() string {
	var abPath string
	_, filename, _, ok := runtime.Caller(0)
	if !ok {
		abPath = path.Dir(filename)
	}
	return abPath
}