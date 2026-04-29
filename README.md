# NASettlementReport

北美结算报告系统 - 基于 .NET 10 + Blazor.Maui + Microsoft.FluentUI 的跨平台应用

## 项目结构

```
NASettlementReport/
├── src/
│   ├── NASettlementReport.Core/           # 核心业务逻辑层
│   ├── NASettlementReport.Infrastructure/ # 基础设施层
│   ├── NASettlementReport.UI/             # UI组件层
│   ├── NASettlementReport.Host/           # 宿主项目
│   │   ├── NASettlementReport.Host/       # MAUI桌面/移动端
│   │   ├── NASettlementReport.Host.Web/   # Web应用
│   │   └── NASettlementReport.Host.Shared/# 共享代码
│   └── NASettlementReport.Tests/          # 测试项目
├── sql/                                   # SQL脚本
│   ├── schemas/                           # 数据库结构
│   ├── procedures/                        # 存储过程
│   └── scripts/                           # 业务脚本
└── docs/                                  # 文档
```

## 技术栈

- .NET 10
- Blazor.Maui (跨平台)
- Microsoft.FluentUI (UI组件)
- SqlSugar (ORM)
- CommunityToolkit.Mvvm (MVVM)

## 目标平台

- Windows桌面
- Web应用
- 移动端

## 业务流程

北美结算报告计算流程（7步骤）：
1. 数据预处理（站点映射、类目映射）
2. 佣金率和配送费率计算
3. 配送货件回填结算时间
4. 结算报告回填配送时间
5. 生成预估结算报告
6. 标记已预估状态
7. 生成最终版汇总报告

## 开发指南

### 构建项目
```bash
dotnet restore
dotnet build
```

### 运行Web应用
```bash
cd src/NASettlementReport.Host/NASettlementReport.Host.Web
dotnet run
```

### 运行MAUI应用
```bash
cd src/NASettlementReport.Host/NASettlementReport.Host
dotnet run -f net10.0-windows
```