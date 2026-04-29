using System;
using System.Collections.Generic;
using System.Data;
using System.Threading.Tasks;

namespace NASettlementReport.Core.Interfaces;

/// <summary>
/// 数据库服务接口
/// </summary>
public interface IDbService
{
    /// <summary>
    /// 执行 SQL 查询返回 DataTable
    /// </summary>
    DataTable ExecuteDataTable(string sql);

    /// <summary>
    /// 执行 SQL 命令
    /// </summary>
    int ExecuteCommand(string sql);

    /// <summary>
    /// 执行 SQL 命令（异步）
    /// </summary>
    Task<int> ExecuteCommandAsync(string sql);

    /// <summary>
    /// 执行存储过程
    /// </summary>
    DataTable ExecuteProcedure(string procedureName, params (string name, object value)[] parameters);

    /// <summary>
    /// 查询实体列表
    /// </summary>
    List<T> QueryList<T>() where T : class, new();

    /// <summary>
    /// 查询实体列表（带条件）
    /// </summary>
    List<T> QueryList<T>(string whereSql, object whereObj = null) where T : class, new();

    /// <summary>
    /// 插入实体
    /// </summary>
    int Insert<T>(T entity) where T : class, new();

    /// <summary>
    /// 批量插入实体
    /// </summary>
    int InsertRange<T>(List<T> entities) where T : class, new();

    /// <summary>
    /// 更新实体
    /// </summary>
    int Update<T>(T entity) where T : class, new();

    /// <summary>
    /// 删除实体
    /// </summary>
    int Delete<T>(T entity) where T : class, new();

    /// <summary>
    /// 获取单值
    /// </summary>
    object GetScalar(string sql);

    /// <summary>
    /// 测试数据库连接
    /// </summary>
    bool TestConnection();
}