package config

var Config *Conf

type Conf struct {
	Mysql 		 MysqlConfig
	Redis 		 RedisConfig
	TestNet 	 TestNetConfig
	MainNet		 MainNetConfig
	Token		 TokenConfig
	Email		 EmailConfig
	DefaultAdmin DefaultAdminConfig
	Threshold	 ThresholdConfig
	Jwt			 JwtConfig
	Env 		 EnvConfig
}

type MysqlConfig struct {
	Address			string `toml:"Address"`
	Port			string `toml:"port"`
	DbName			string `toml:"db_name"`
	UserName		string `toml:"username"`
	PassWord		string `toml:"password"`
	MaxOpenConns	int	   `toml:"max_open_conns"`		
	MaxIdleConns	int    `toml:"max_idle_conns"`		// 最大空闲数连接数
	MaxLifeTime		int    `toml:"max_life_time"`
}

type RedisConfig struct {
	Address			string `toml:"address"`
	Port			string `toml:"port"`
	Db				string `toml:"db"`
	Password		string `toml:"password"`
	MaxIdle			int    `toml:"max_idle"`
	MaxActive		int    `toml:"max_active"`
	IdleTimeout		int    `toml:"idle_timeout"`
}

type TestNetConfig struct {
	ChainId			int `toml:"chain_id"`
	MetUrl			string `toml:"met_url"`
	PlgrAddress		string `toml:"plgr_address"`
	PledgePoolToken	string `toml:"pledge_pool_token"`
	BscPledgeOracle	string `toml:"bsc_pledge_oracle_token"`
}

type MainNetConfig struct {
	ChainId			int `toml:"chain_id"`
	MetUrl			string `toml:"met_url"`
	PlgrAddress		string `toml:"plgr_address"`
	PledgePoolToken	string `toml:"pledge_pool_token"`
	BscPledgeOracle	string `toml:"bsc_pledge_oracle_token"`
}

type EmailConfig struct {
	UserName		string `toml:"user_name"`
	Pwd				string `toml:"pwd"`
	Host			string `toml:"host"`
	Port			string `toml:"port"`
	From			string `toml:"from"`
	Subject			string `toml:"subject"`
	To				[]string `toml:"to"`
	Cc				[]string `toml:"cc"`
}

type ThresholdConfig struct {
	PledgePoolTokenThresholdBnb		string `toml:"pledge_pool_token_threshold_bnb"`
}

type DefaultAdminConfig struct {
	Username	string `toml:"username"`
	Password	string `toml:"password"`
}

type JwtConfig struct {
	SecretKey	string `toml:"secret_key"`
	ExpireTime	int    `toml:"expire_time"`
}

// 直接配置环境变量
type EnvConfig struct {
	Env	string `toml:"env"`
}

type TokenConfig struct {
	LogoUrl		string `toml:"logo_url"`
}