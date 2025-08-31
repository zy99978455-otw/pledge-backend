package models

import (
	"pledge-backend/db" // 导入数据库包，用于数据库操作
)

// PoolData 表示数据库中存储的池数据的结构，动态财务数据
type PoolData struct {
	Id                     int    `json:"-" gorm:"column:id;primaryKey;autoIncrement"`                        // 池数据的唯一标识符，主键，自动递增，不包含在 JSON 输出中
	PoolID                 int    `json:"pool_id" gorm:"column:pool_id;"`                                     // 池的标识符
	ChainId                string `json:"chain_id" gorm:"column:chain_id"`                                    // 区块链标识符（如链 ID）
	FinishAmountBorrow     string `json:"finish_amount_borrow" gorm:"column:finish_amount_borrow"`            // 已完成的借贷总额
	FinishAmountLend       string `json:"finish_amount_lend" gorm:"column:finish_amount_lend"`                // 已完成的放贷总额
	LiquidationAmounBorrow string `json:"liquidation_amoun_borrow" gorm:"column:liquidation_amoun_borrow"`    // 需清算的借贷金额
	LiquidationAmounLend   string `json:"liquidation_amoun_lend" gorm:"column:liquidation_amoun_lend"`        // 需清算的放贷金额
	SettleAmountBorrow     string `json:"settle_amount_borrow" gorm:"column:settle_amount_borrow"`            // 已结算的借贷金额
	SettleAmountLend       string `json:"settle_amount_lend" gorm:"column:settle_amount_lend"`                // 已结算的放贷金额
	CreatedAt              string `json:"created_at" gorm:"column:created_at"`                                // 记录创建时间
	UpdatedAt              string `json:"updated_at" gorm:"column:updated_at"`                                // 记录最后更新时间
}

// PoolDataInfoRes 是包含索引和池数据的响应结构
type PoolDataInfoRes struct {
	Index    int      `json:"index"`    // 池数据的索引（基于 PoolID 计算）
	PoolData PoolData `json:"pool_data"` // 嵌入的 PoolData 结构体，包含池的详细信息
}

// NewPoolData 创建并返回一个新的 PoolData 实例
func NewPoolData() *PoolData {
	return &PoolData{}
}

// TableName 指定 PoolData 结构体对应的数据库表名
func (p *PoolData) TableName() string {
	return "pooldata" // 将 PoolData 结构体映射到数据库中的 "pooldata" 表
}

// PoolDataInfo 根据给定的链 ID 获取池数据，并填充响应切片
// 参数:
// - chainId: 用于过滤池数据的区块链 ID
// - res: 指向 PoolDataInfoRes 切片的指针，用于存储查询结果
// 返回:
// - error: 如果数据库查询出错，返回错误；否则返回 nil
func (p *PoolData) PoolDataInfo(chainId int, res *[]PoolDataInfoRes) error {
	var poolData []PoolData // 用于存储数据库查询结果的切片

	// 查询 "pooldata" 表，获取匹配指定 chainId 的记录，按 pool_id 升序排序
	err := db.Mysql.Table("pooldata").Where("chain_id=?", chainId).Order("pool_id asc").Find(&poolData).Debug().Error
	if err != nil {
		return err // 如果查询出错，返回错误
	}

	// 遍历查询结果，构建响应对象
	for _, v := range poolData {
		*res = append(*res, PoolDataInfoRes{
			Index:    v.PoolID - 1, // 通过 PoolID 减 1 计算索引
			PoolData: v,            // 将 PoolData 结构体包含在响应中
		})
	}
	return nil // 返回 nil 表示执行成功
}