%%----------------------------------------------------
%% @doc 通用合并 合并指定表所有数据所有字段
%% 
%% @author shawn 
%% @end
%%----------------------------------------------------
-module(merge_dao_mergeall_accid).

-export([
        do_init/1
        ,do_convert/2
        ,do_end/1
        ,delete_expire/1
    ]
).

-include("common.hrl").
-include("merge.hrl").

do_init(Table = #merge_table{server = #merge_server{index = 1}}) ->
    merge_util:batch_insert_offset(Table, undefined);
do_init(Table = #merge_table{table = TableName, server = #merge_server{schema = Schema, target_schema = TargetSchema}}) ->
    {ok, MaxId} = merge_db:get_one(?merge_target, list_to_binary(io_lib:format("select IFNULL(MAX(id), 0) from ~s", [TableName]))),
    {ok, AllColumns} = merge_db:get_columns(?merge_target, TableName),
    Cloumns = "`" ++ string:join(AllColumns -- ["id"], "`,`") ++ "`",
    Sql = util:fbin(<<"replace into ~s.~s(id,~s) select id+~w id,~s from ~s.~s">>,[TargetSchema, TableName, Cloumns, MaxId, Cloumns, Schema, TableName]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} -> 
            ?INFO("搬移数据表[~s][~s]数量:~w", [Schema, TableName, Num]),
            {ok, [], Table};
        {error, Reason} -> {error, Reason}
    end.

%% 处理数据
do_convert([], Table) -> {ok, Table}.

%% 最后执行一下,释放资源
do_end(_Table) -> ignore.

%% 删除过期数据
delete_expire(Table) ->
    merge_util:delete_expire(Table, undefined).
