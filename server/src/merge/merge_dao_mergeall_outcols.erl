%%----------------------------------------------------
%% @doc 通用合并 合并指定表所有数据所有字段
%%
%% @author shawn
%% @end
%%----------------------------------------------------
-module(merge_dao_mergeall_outcols).

-export([
        do_init/1
        ,do_convert/2
        ,do_end/1
        ,delete_expire/1
    ]
).

-include("common.hrl").
-include("merge.hrl").

do_init(Table = #merge_table{table = TableName, server = #merge_server{index = 1}, columns = Columns}) ->
    {ok, AllColumns} = merge_db:get_columns(?merge_target, TableName),
    merge_util:batch_insert_offset(Table, "`" ++ string:join(AllColumns -- Columns, "`,`") ++ "`");
do_init(Table = #merge_table{table = TableName, columns = Columns}) ->
    {ok, AllColumns} = merge_db:get_columns(?merge_target, TableName),
    merge_util:batch_replace_offset(Table, "`" ++ string:join(AllColumns -- Columns, "`,`") ++ "`").

%% 处理数据
do_convert([], Table) -> {ok, Table}.

%% 最后执行一下,释放资源
do_end(_Table) -> ignore.

%% 删除过期数据
delete_expire(Table) ->
    merge_util:delete_expire(Table, undefined).
