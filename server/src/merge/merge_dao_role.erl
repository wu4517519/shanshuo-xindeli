%%----------------------------------------------------
%% @doc 角色表
%% 
%% @author shawn 
%% @end
%%----------------------------------------------------
-module(merge_dao_role).

-export([
        do_init/1
        ,do_convert/2
        ,do_end/1
        ,update_srv_id/1
        ,delete_expire/1
    ]
).

-include("common.hrl").
-include("merge.hrl").
-define(key(Name), string:to_lower(util:to_list(Name))).

%% 只执行一次
do_init(Table = #merge_table{server = #merge_server{index = 1}}) ->
    ok = do_role_name(),
    merge_db:exec(?merge_target, <<"ALTER TABLE role DROP INDEX name">>),
    merge_util:batch_insert_offset(Table, undefined);
do_init(Table) ->
    merge_util:batch_insert_offset(Table, undefined).

%% 处理数据
do_convert([], Table) -> {ok, Table}.

%% 最后执行一下,释放资源
do_end(_Table = #merge_table{server = #merge_server{index = Index, size = Size}}) when  Index =:= Size -> 
    ?INFO("正在修改角色名称..."),
    update_role_name(ets:tab2list(ets_merge_role_name)),
    ok = update_repeat_role_name(),
    merge_db:exec(?merge_target, <<"ALTER TABLE role ADD UNIQUE `name`(`name`)">>),
    ?INFO("完成修改角色名称"),
    ignore;
do_end(_Table) -> ignore.

%% 纠正SrvId
update_srv_id(_Table = #merge_table{old_srv_id = OldSrvId, new_srv_id = NewSrvId}) ->
    Sql = <<"update role set srv_id = ? where srv_id = ? ">>,
    case merge_db:exec(?merge_target, Sql, [NewSrvId, OldSrvId]) of
        {ok, _} -> 
            ok;
        {error, Msg} -> 
            {error, Msg}
    end.

%% 删除过期数据
delete_expire(_Table) ->
    merge_util:delete_expire(role, undefined).

%% 修改重名问题
update_repeat_role_name() ->
    Sql = <<"select name from role group by name having count(*) > 1">>,
    case merge_db:get_all(?merge_target, Sql, []) of
        {ok, Data} ->
            update_repeat_role_name(Data);
        {error, Reason} ->
            {error, Reason}
    end.
update_repeat_role_name([]) -> ok;
update_repeat_role_name([RoleName | T]) ->
    Sql = <<"select name, rid, srv_id, lev, power from role where name = ? order by lev desc, power desc">>,
    case merge_db:get_all(?merge_target, Sql, [RoleName]) of
        {ok, [_ | Data]} ->
            ok = do_update_repeat_role_name(Data),
            update_repeat_role_name(T);
        {error, Reason} ->
            {error, Reason}
    end.

do_update_repeat_role_name([]) -> ok;
do_update_repeat_role_name([[Name, Rid, SrvId, _Lev, _Power] | T]) ->
    {ok, NewName} = convert_role_name2(SrvId, Name),
    Sql1 = <<"update role set name = ? where rid = ? and srv_id = ?">>,
    case merge_db:exec(?merge_target, Sql1, [NewName, Rid, SrvId]) of
        {ok, _} ->
            do_update_repeat_role_name(T);
        {error, Msg} -> 
            ?ERR("error===~ts ~w ~s ~w", [NewName, Rid, SrvId, Msg]),
            {error, Msg}
    end.

convert_role_name2(SrvId, Name) ->
    [ZoneId | _T] = lists:reverse(re:split(bitstring_to_list(SrvId), "_", [{return, list}])),
    NewName = util:fbin(<<"【S~s】~ts"/utf8>>, [ZoneId, Name]),
    case merge_db:get_one(?merge_target, <<"select count(*) from role where name = ?">>, [NewName]) of
        {ok, 0} -> {ok, NewName};
        {ok, _} -> convert_role_name3(NewName, 1);
        Err -> Err
    end.
convert_role_name3(Name, Num) ->
    NewName = util:fbin("~ts~w", [Name, Num]),
    case merge_db:get_one(?merge_target, <<"select count(*) from role where name = ?">>, [NewName]) of
        {ok, 0} -> {ok, NewName};
        {ok, _} -> convert_role_name3(NewName, Num + 1);
        Err -> Err
    end.

%%----------------------------------------------------
%%----------------------------------------------------

%% 获取角色名字信息
get_roles_name(DataSource) ->
    Sql = <<"select rid, srv_id, name, lev, power from role">>,
    case merge_db:get_all4page(DataSource, Sql, [], 3000) of
        {ok, Data} -> {ok, Data};
        {error, Reason} -> {error, Reason}
    end.

update_role_name([]) -> ok;
update_role_name([#merge_role_name{role_id = {RoleId, SrvId}, name = RoleName} | T]) ->
    Sql = <<"update role set name = ? where rid = ? and srv_id = ?">>,
    case merge_db:exec(?merge_target, Sql, [RoleName, RoleId, SrvId]) of
        {ok, _} ->
            update_role_name(T);
        {error, Msg} -> 
            throw({update_role_name, {RoleId, SrvId}, Msg})
    end.

%% 处理重的角色名
do_role_name() ->
    ets:new(ets_merge_role_name_temp, [set, named_table, public, {keypos, #merge_role_name.key}]),
    ets:new(ets_merge_role_name, [set, named_table, public, {keypos, #merge_role_name.key}]),
    SrvList = merge_util:all_server(),
    deal_role_name_srv(SrvList, 1, length(SrvList)),
    ok.

deal_role_name([], _DataSource, _Index, _Size) -> ok;
%% 一个服,不用处理重名
deal_role_name([[RoleId, SrvId, Name, Lev, Power] | T], DataSource, 1, Size) ->
    ets:insert(ets_merge_role_name_temp, #merge_role_name{key = ?key(Name), role_id = {RoleId, SrvId}, name = Name, lev = Lev, power = Power, data_source = DataSource}),
    deal_role_name(T, DataSource, 1, Size);
deal_role_name([[RoleId, SrvId, Name, Lev, Power] | T], DataSource, Index, Size) ->
    case ets:lookup(ets_merge_role_name_temp, ?key(Name)) of
        [] -> 
            case Index =/= Size of
                true -> 
                    ets:insert(ets_merge_role_name_temp, #merge_role_name{key = ?key(Name), role_id = {RoleId, SrvId}, name = Name, lev = Lev, power  = Power, data_source = DataSource});
                false -> ignore
            end,
            ignore;
        [#merge_role_name{role_id = {ORoleId, OSrvId}, name = OName, lev = OLev, power = OPower, data_source = ODataSource}] ->
            case compare_role({Lev, Power}, {OLev, OPower}) of
                true -> 
                    NewName = convert_role_name2(RoleId, SrvId, Name, Lev, DataSource),
                    ets:insert(ets_merge_role_name, #merge_role_name{key = ?key(NewName), role_id = {RoleId, SrvId}, name = NewName});
                false -> 
                    ets:insert(ets_merge_role_name_temp, #merge_role_name{key = ?key(Name), role_id = {RoleId, SrvId}, name = Name, lev = Lev, data_source = DataSource}),
                    NewOName = convert_role_name2(ORoleId, OSrvId, OName, OLev, ODataSource),
                    ets:insert(ets_merge_role_name, #merge_role_name{key = ?key(NewOName), role_id = {ORoleId, OSrvId}, name = NewOName})
            end
    end,
    deal_role_name(T, DataSource, Index, Size).
compare_role({Lev, APower}, {Lev, BPower}) -> APower < BPower;
compare_role({ALev, _APower}, {BLev, _BPower}) -> ALev < BLev;
compare_role(_A, _B) -> false.

deal_role_name_srv([], _Index, _Size) -> ok;
deal_role_name_srv([#merge_server{data_source = DataSource} | T], Index, Size) ->
    {ok, RoleNameList} = get_roles_name(DataSource),
    ok = deal_role_name(RoleNameList, DataSource, Index, Size),
    deal_role_name_srv(T, Index + 1, Size).

convert_role_name2(RoleId, SrvId, Name, Lev, DataSource) ->
    [SrvSn | _T] = lists:reverse(re:split(bitstring_to_list(SrvId), "_", [{return, list}])),
    RoleName = util:fbin(<<"【S~s】~ts"/utf8>>, [SrvSn, Name]),
    case ets:lookup(ets_merge_role_name_temp, ?key(RoleName)) of
        [] -> 
            ets:insert(ets_merge_role_name_temp, #merge_role_name{key = ?key(RoleName), role_id = {RoleId, SrvId}, name = RoleName, lev = Lev, data_source = DataSource}),
            RoleName;
        _ ->
            convert_role_name3(RoleId, SrvId, Name, Lev, DataSource, RoleName, 1)
    end.
convert_role_name3(RoleId, SrvId, Name, Lev, DataSource, RoleName, Num) ->
    NewRoleName = util:fbin("~ts~w", [RoleName, Num]),
    case ets:lookup(ets_merge_role_name_temp, ?key(NewRoleName)) of
        [] -> 
            ets:insert(ets_merge_role_name_temp, #merge_role_name{key = ?key(NewRoleName), role_id = {RoleId, SrvId}, name = NewRoleName, lev = Lev, data_source = DataSource}),
            NewRoleName;
        _ ->
            convert_role_name3(RoleId, SrvId, Name, Lev, DataSource, RoleName, Num + 1)
    end.
