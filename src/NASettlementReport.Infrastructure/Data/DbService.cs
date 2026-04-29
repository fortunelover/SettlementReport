using NASettlementReport.Core.Interfaces;
using SqlSugar;
using System;
using System.Collections.Generic;
using System.Data;
using System.Threading.Tasks;

namespace NASettlementReport.Infrastructure.Data;

/// <summary>
/// 数据库服务 - 基于 SqlSugar 实现
/// </summary>
public class DbService : IDbService
{
    private SqlSugarScope _db;
    private string _connectionString;

    /// <summary>
    /// 构造函数
    /// </summary>
    public DbService()
    {
    }

    /// <summary>
    /// 构造函数（带连接字符串）
    /// </summary>
    public DbService(string connectionString)
    {
        Initialize(connectionString);
    }

    /// <summary>
    /// 初始化数据库连接
    /// </summary>
    public void Initialize(string connectionString)
    {
        _connectionString = connectionString;
        _db = new SqlSugarScope(new ConnectionConfig()
        {
            ConnectionString = connectionString,
            DbType = SqlSugar.DbType.SqlServer,
            IsAutoCloseConnection = true,
            ConfigureExternalServices = new ConfigureExternalServices
            {
                EntityService = (c, p) =>
                {
                    if (c.PropertyType.IsGenericType && c.PropertyType.GetGenericTypeDefinition() == typeof(Nullable<>))
                    {
                        p.IsNullable = true;
                    }
                }
            },
            MoreSettings = new ConnMoreSettings()
            {
                IsAutoRemoveDataCache = true
            }
        });
        _db.Ado.CommandTimeOut = 300;
    }

    /// <summary>
    /// 获取 SqlSugar 实例
    /// </summary>
    public SqlSugarScope GetDb()
    {
        return _db;
    }

    /// <summary>
    /// 执行 SQL 查询返回 DataTable
    /// </summary>
    public DataTable ExecuteDataTable(string sql)
    {
        return _db.Ado.GetDataTable(sql);
    }

    /// <summary>
    /// 执行 SQL 命令
    /// </summary>
    public int ExecuteCommand(string sql)
    {
        return _db.Ado.ExecuteCommand(sql);
    }

    /// <summary>
    /// 执行 SQL 命令（异步）
    /// </summary>
    public async Task<int> ExecuteCommandAsync(string sql)
    {
        return await _db.Ado.ExecuteCommandAsync(sql);
    }

    /// <summary>
    /// 执行存储过程
    /// </summary>
    public DataTable ExecuteProcedure(string procedureName, params (string name, object value)[] parameters)
    {
        var dbParams = new SugarParameter[parameters.Length];
        for (int i = 0; i < parameters.Length; i++)
        {
            dbParams[i] = new SugarParameter(parameters[i].name, parameters[i].value);
        }
        return _db.Ado.UseStoredProcedure().GetDataTable(procedureName, dbParams);
    }

    /// <summary>
    /// 执行存储过程（异步）
    /// </summary>
    public async Task<DataTable> ExecuteProcedureAsync(string procedureName, params (string name, object value)[] parameters)
    {
        var dbParams = new SugarParameter[parameters.Length];
        for (int i = 0; i < parameters.Length; i++)
        {
            dbParams[i] = new SugarParameter(parameters[i].name, parameters[i].value);
        }
        return await _db.Ado.UseStoredProcedure().GetDataTableAsync(procedureName, dbParams);
    }

    /// <summary>
    /// 查询实体列表
    /// </summary>
    public List<T> QueryList<T>() where T : class, new()
    {
        return _db.Queryable<T>().ToList();
    }

    /// <summary>
    /// 查询实体列表（带条件）
    /// </summary>
    public List<T> QueryList<T>(string whereSql, object whereObj = null) where T : class, new()
    {
        return _db.Queryable<T>().Where(whereSql, whereObj).ToList();
    }

    /// <summary>
    /// 插入实体
    /// </summary>
    public int Insert<T>(T entity) where T : class, new()
    {
        return _db.Insertable(entity).ExecuteCommand();
    }

    /// <summary>
    /// 批量插入实体
    /// </summary>
    public int InsertRange<T>(List<T> entities) where T : class, new()
    {
        return _db.Insertable(entities).ExecuteCommand();
    }

    /// <summary>
    /// 更新实体
    /// </summary>
    public int Update<T>(T entity) where T : class, new()
    {
        return _db.Updateable(entity).ExecuteCommand();
    }

    /// <summary>
    /// 删除实体
    /// </summary>
    public int Delete<T>(T entity) where T : class, new()
    {
        return _db.Deleteable(entity).ExecuteCommand();
    }

    /// <summary>
    /// 获取单值
    /// </summary>
    public object GetScalar(string sql)
    {
        return _db.Ado.GetScalar(sql);
    }

    /// <summary>
    /// 开始事务
    /// </summary>
    public void BeginTran()
    {
        _db.Ado.BeginTran();
    }

    /// <summary>
    /// 提交事务
    /// </summary>
    public void CommitTran()
    {
        _db.Ado.CommitTran();
    }

    /// <summary>
    /// 回滚事务
    /// </summary>
    public void RollbackTran()
    {
        _db.Ado.RollbackTran();
    }

    /// <summary>
    /// 执行带重试的命令
    /// </summary>
    public int ExecuteCommandWithRetry(string sql, int retryCount = 3, int retryIntervalMs = 2000)
    {
        for (int i = 0; i < retryCount; i++)
        {
            try
            {
                return _db.Ado.ExecuteCommand(sql);
            }
            catch (Exception ex)
            {
                Console.WriteLine($"ExecuteCommandWithRetry 第{i + 1}次失败: {ex.Message}");
                if (i < retryCount - 1)
                {
                    System.Threading.Thread.Sleep(retryIntervalMs);
                }
                else throw;
            }
        }
        return 0;
    }

    /// <summary>
    /// 测试数据库连接
    /// </summary>
    public bool TestConnection()
    {
        try
        {
            _db.Ado.ExecuteCommand("SELECT 1");
            return true;
        }
        catch
        {
            return false;
        }
    }
}