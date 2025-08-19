%% ---------------------------------------
%% @doc
%% 数据库查询缓冲模块（用于延时sql查询，如写日志
%% 需要在sys_boot:db_buffer_list/1 里进行配置
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(db_buffer).
-export([
        send_query/3,
        writeback/1, writeback_all/1,

        %% 不公开部分
        base_init/1
    ]
).
-include("common.hrl").
-include("db_buffer.hrl").


%% @hidden
%% @spec base_init(StartList) -> void()
%% @doc 启动缓冲服务需要的ets
base_init([]) -> ok;
base_init([F|T]) ->
    ets:new(element(1, F), [public, named_table, ordered_set, {keypos, #dbb_data.id}]),
    base_init(T).

%% @spec send_query(Name, Sql, Args) -> void()
%% Name = atom()
%% Sql = undefined | string() | FMA
%% MFA = {M, F, A}
%% @doc 将查询放入缓冲区（不会立即执行，待有空的时候再进行
send_query(Name, Sql, Args)
when is_binary(Sql) ->
    do_insert(Name, #dbb_data{sql=?b2l(Sql), args=Args}),
    ok;
send_query(Name, Sql, Args)
when Sql == undefined orelse is_list(Sql) ->
    do_insert(Name, #dbb_data{sql=Sql, args=Args}),
    ok;
send_query(Name, MFA = {_M, _F, _A}, Args) ->
    do_insert(Name, #dbb_data{sql=MFA, args=Args}),
    ok.

%% @spec writeback(Name) -> void()
%% @doc 立即回写
writeback(Name) ->
    erlang:send(Name, writeback),
    ok.

%% @spec writeback_all(Name) -> void()
%% @doc 立即回写所有数据
writeback_all(Name) ->
    erlang:send(Name, writeback_all),
    ok.

do_insert(Name, Data) ->
    case is_pid(whereis(Name)) of
        true ->
            erlang:send(Name, {insert, Name, Data});
        false ->
            ?ERR("[~w]日志进程不存在Data:~w", [Name, Data])
    end,
    ok.
