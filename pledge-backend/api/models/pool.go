package models

import (
	"encoding/json"                    // 导入 JSON 包，用于序列化和反序列化 JSON 数据
	"pledge-backend/api/models/request" // 导入请求模型包，包含搜索请求的结构体
	"pledge-backend/db"                // 导入数据库包，用于数据库操作
	"pledge-backend/schedule/models"   // 导入调度模型包，包含 PoolBase、LendToken 和 BorrowToken 结构体
)

// Pool 表示池的综合信息，结合了 PoolBase 和 PoolData 的数据，用于响应前端请求
type Pool struct {
	PoolID                 int      `json:"pool_id"`                   // 池的标识符
	SettleTime             string   `json:"settleTime"`                // 结算时间
	EndTime                string   `json:"endTime"`                   // 池的结束时间
	InterestRate           string   `json:"interestRate"`              // 利率
	MaxSupply              string   `json:"maxSupply"`                 // 最大供应量
	LendSupply             string   `json:"lendSupply"`                // 放贷供应量
	BorrowSupply           string   `json:"borrowSupply"`              // 借贷供应量
	MartgageRate           string   `json:"martgageRate"`              // 抵押率
	LendToken              string   `json:"lendToken"`                 // 放贷代币名称
	LendTokenSymbol        string   `json:"lend_token_symbol"`         // 放贷代币符号（未在代码中使用，可能为扩展字段）
	BorrowToken            string   `json:"borrowToken"`               // 借贷代币名称
	BorrowTokenSymbol      string   `json:"borrow_token_symbol"`       // 借贷代币符号（未在代码中使用，可能为扩展字段）
	State                  string   `json:"state"`                     // 池的状态（如活跃、关闭）
	SpCoin                 string   `json:"spCoin"`                    // SP 代币
	JpCoin                 string   `json:"jpCoin"`                    // JP 代币
	AutoLiquidateThreshold string   `json:"autoLiquidateThreshold"`    // 自动清算阈值
	Pooldata               PoolData `json:"pooldata"`                  // 嵌入的 PoolData 结构体，包含池的动态财务数据
}

// NewPool 创建并返回一个新的 Pool 实例
func NewPool() *Pool {
	return &Pool{}
}

// Pagination 根据搜索条件分页查询池信息，结合 poolbases 和 pooldata 表的数据
// 参数:
// - req: 搜索请求，包含链 ID、页码和每页大小
// - whereCondition: 查询的 WHERE 条件，用于过滤 poolbases 表
// 返回:
// - error: 如果数据库查询或 JSON 反序列化出错，返回错误；否则返回 nil
// - int64: 符合条件的记录总数
// - []Pool: 查询到的池数据列表
func (p *Pool) Pagination(req *request.Search, whereCondition string) (error, int64, []Pool) {
	var total int64                   // 记录符合条件的记录总数
	pools := []Pool{}                 // 存储最终返回的池数据列表
	poolBase := []models.PoolBase{}   // 存储从 poolbases 表查询的临时数据

	// 统计 poolbases 表中符合 whereCondition 的记录总数
	db.Mysql.Table("poolbases").Where(whereCondition).Count(&total)

	// 分页查询 poolbases 表，按 pool_id 降序排序，限制每页大小和偏移量
	err := db.Mysql.Table("poolbases").Where(whereCondition).Order("pool_id desc").Limit(req.PageSize).Offset((req.Page-1)*req.PageSize).Find(&poolBase).Debug().Error
	if err != nil {
		return err, 0, nil // 如果查询出错，返回错误
	}

	// 遍历 poolbases 查询结果，构建 Pool 结构体
	for _, b := range poolBase {
		// 查询对应的 pooldata 数据，基于 chain_id
		poolData := PoolData{}
		err = db.Mysql.Table("pooldata").Where("chain_id=?", req.ChainID).First(&poolData).Debug().Error
		if err != nil {
			return err, 0, nil // 如果查询 pooldata 出错，返回错误
		}

		// 反序列化放贷代币信息
		var lendToken models.LendToken
		_ = json.Unmarshal([]byte(b.LendTokenInfo), &lendToken) // 将 JSON 字符串转为 LendToken 结构体

		// 反序列化借贷代币信息
		var borrowToken models.BorrowToken
		_ = json.Unmarshal([]byte(b.BorrowTokenInfo), &borrowToken) // 将 JSON 字符串转为 BorrowToken 结构体

		// 构造 Pool 结构体并添加到结果列表
		pools = append(pools, Pool{
			PoolID:                 b.PoolId,
			SettleTime:             b.SettleTime,
			EndTime:                b.EndTime,
			InterestRate:           b.InterestRate,
			MaxSupply:              b.MaxSupply,
			LendSupply:             b.LendSupply,
			BorrowSupply:           b.BorrowSupply,
			MartgageRate:           b.MartgageRate,
			LendToken:              lendToken.TokenName, // 从 LendTokenInfo 中获取代币名称
			BorrowToken:            borrowToken.TokenName, // 从 BorrowTokenInfo 中获取代币名称
			State:                  b.State,
			SpCoin:                 b.SpCoin,
			JpCoin:                 b.JpCoin,
			AutoLiquidateThreshold: b.AutoLiquidateThreshold,
			Pooldata:               poolData, // 嵌入查询到的 PoolData 数据
		})
	}
	return nil, total, pools // 返回成功结果、记录总数和池数据列表
}