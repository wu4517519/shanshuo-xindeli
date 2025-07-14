%%----------------------------------------------------
%% 数据库缓冲服务监控树
%%
%% @author cayleung@gmail.com
%%----------------------------------------------------
-module(sup_db_buffer).
-behaviour(supervisor).
-export([start_link/1, init/1, stop_srv/0, db_buffer_list/1]).
-include("common.hrl").
-include("log.hrl").

start_link(SrvType) ->
    ?INFO("开始启动..."),
    Res = supervisor:start_link({local, ?MODULE}, ?MODULE, []),
    start_srv(db_buffer_list(SrvType)),
    Res.

init([]) ->
    {ok, {{one_for_one, 50, 1}, []}}.


start_srv([]) -> ok;
start_srv([{Name, Opt}|T]) ->
    ChileSpec = {Name, {db_buffer_server, start_link, [Name, Opt]}, permanent, 10000, worker, [db_buffer_server]},
    case supervisor:start_child(?MODULE, ChileSpec) of
    {ok, _} -> start_srv(T);
    {error, Reason} ->
        ?ERR("缓冲服务~w启动失败原因：~w", [Name, Reason]),
        exit({error, {Name, Reason}})
    end.


stop_srv() ->
    case is_pid(whereis(?MODULE)) of
    true -> stop_srv(supervisor:which_children(?MODULE));
    false -> ok
    end.

stop_srv([]) -> ok;
stop_srv([SrvChildSpec|T]) ->
    catch supervisor:terminate_child(?MODULE, element(1, SrvChildSpec)),
    stop_srv(T).

%% @doc 数据库查询缓冲配置
%% 缓冲服务名
%% {Name::atom(), Option::[term()]}
%%
%% db_buffer详解
%% 首先需要在下面定义启动参数
%% {Name, Opts}
%% Opts可以使用选项
%% {interval, MS}   回写间隔
%% {number, Num}    回写条数
%% {mode, Mode}     回写模式（batch批量|once单条
%% {callback, {M, F} 回调函数
%% {sql, Mix}       回写sql
%% Mix 可以是
%% {batch_insert, TabName, Keys} 批量写如和batch模式配合使用
%% {insert, SqlStr}
%% {M, F, A}        M:F(A..) -> SqlStr
%% SqlStr   sql语句

%% sql写入方法
%% db_buffer:send_query(Name, Sql, Args) -> void()
%% Name = atom()
%% Sql = string() | MFA | undefined
%% Args = [term()]
%% 当Opt里有定义sql时，Sql参数为undefined

%% 批量回写
%% db_buffer:writeback(Name) -> void()
%% 批量回写所有
%% db_buffer:writeback_all(Name) -> void()
db_buffer_list(zone) ->
    [
        {log_error, [{interval, ?sec_ms(10)}, {number, 1000}, {mode, batch}
                , {sql, {batch_insert, log_error, [msg]}}]
        }
        %% 客户端报错
        , {log_cli_error, [{interval, ?sec_ms(10)}, {number, 1000}, {mode, batch}
                , {sql, {batch_insert, log_cli_error, [rid, srv_id, channel, msg]}}]
        } 
        %% 邮件日志
        , {log_mail, [{interval, ?minu_ms(5)}, {number, 1000}, {mode, batch}
                , {sql, {batch_insert, log_mail, [mail_id, group_id, type, from_name, to_rid, to_srv_id, channel, gold, coin, subject, content, assets, items, ctime, remark]}}]
        }

    ];
db_buffer_list(center) ->
    [
    ];
db_buffer_list(_SrvType) -> [].
