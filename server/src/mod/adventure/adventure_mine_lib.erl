%%----------------------------------------------------
%% 矿战
%%
%% @author 
%%----------------------------------------------------
-module(adventure_mine_lib).
-export([
    get_adventure_mine_floor/2
    ,get_adventure_mine_floor_cli/2
    ,get_adventure_mine_hole/3
    ,get_group_id/1
    ,get_log/1
    ,get_lock/3
    ,get_lock_partner_ids/1
    ,get_lock_partner_ids_except/3
    ,get_owned_floor/1
    ,get_mine_owned/1
    ,get_mine_owned_num/1
    ,get_max_floor/1
    ,get_mine_hook_group/1
    ,get_mine_hook_group/3
    ,get_zone_pid/1
    ,get_used_hallows/1
    ,cluster_get_adventure_mine_floor_cli/2
    ,cluster_get_adventure_mine_hole/3
    ,cluster_get_group_id/1
    ,cluster_get_lock_partner_ids/1
    ,cluster_get_lock_partner_ids_except/3
    ,cluster_get_owned_floor/1
    ,cluster_get_mine_owned/1
    ,cluster_get_mine_owned_num/1
    ,cluster_get_mine_hook_group/1
    ,cluster_get_mine_hook_group/3
    ,cluster_get_zone_pid/1
    ,cluster_get_used_hallows/1
]).
-include("common.hrl").
-include("role.hrl").
-include("adventure.hrl").
-include("adventure_mine.hrl").

%% 获取矿脉层数据
-spec get_adventure_mine_floor(pos_integer(), pos_integer()) -> {ok, #adventure_mine_floor{}} | false.
get_adventure_mine_floor(GroupId, Floor) ->
    case ets:lookup(adventure_mine_floor, {GroupId, Floor}) of
        [AMF = #adventure_mine_floor{}] -> {ok, AMF};
        _ -> false
    end.

%% 获取矿脉层基础数据，用于客户端展示
get_adventure_mine_floor_cli(GroupId, Floor) ->
    case get_adventure_mine_floor(GroupId, Floor) of
        {ok, #adventure_mine_floor{list = List}} ->
            CliL = to_mine_cli(List, GroupId, Floor, date:unixtime(), []),
            {ok, CliL};
        _ ->
            false
    end.

to_mine_cli([], _GroupId, _FloorId, _Now, CliL) ->
    CliL;
to_mine_cli([Hole = #adventure_mine_hole{room_id = RoomId, cool_time = CoolTime} | Other], GroupId, FloorId, Now, CliL) ->
    if
        CoolTime >= Now -> to_mine_cli(Other, GroupId, FloorId, Now, [{Hole, 2} | CliL]); %% 保护期
        true ->
            #adventure_mine_fight_lock{is_fight = IsFight} = adventure_mine_lib:get_lock(GroupId, FloorId, RoomId),
            Status = util:if_true(IsFight == ?true, 1, 0),
            to_mine_cli(Other, GroupId, FloorId, Now, [{Hole, Status} | CliL])
    end.

%% 获取具体矿脉
-spec get_adventure_mine_hole(pos_integer(), pos_integer(), pos_integer()) -> {ok, #adventure_mine_hole{}} | false.
get_adventure_mine_hole(GroupId, Floor, RoomId) ->
    case get_adventure_mine_floor(GroupId, Floor) of
        {ok, #adventure_mine_floor{list = List}} ->
            case lists:keyfind(RoomId, #adventure_mine_hole.room_id, List) of
                Hole = #adventure_mine_hole{} ->
                    {ok, Hole};
                _ ->
                    false
            end;
        _ ->
            false
    end.

%% 根据角色ID获取组
-spec get_group_id(role_id()) -> pos_integer().
get_group_id(RoleId) ->
    case ets:lookup(adventure_mine_role, RoleId) of
        [#adventure_mine_role{group_id = 0}] ->
            ?ERR("~w没有矿战分组临时取组1", [RoleId]),
            1;    %% 分组后才上传的，也给放进1组里
        [#adventure_mine_role{group_id = GroupId}] -> GroupId;
        _ ->
            ?ERR("~w找不到矿战分组,给他手动分组", [RoleId]),
            role_lib:cast(by_id, RoleId, {adventure_mine_mgr, sync_role, []}),
            0
    end.

%% @doc 获取角色日志
-spec get_log(role_id()) -> #adventure_mine_role_log{}.
get_log(RoleId) ->
    case ets:lookup(adventure_mine_role_log, RoleId) of
        [Log] -> Log;
        _ ->
            case dets:lookup(adventure_mine_role_log, RoleId) of
                [Log] ->
                    ets:insert(adventure_mine_role_log, Log),
                    Log;
                [] ->
                    Log = #adventure_mine_role_log{id = RoleId},
                    ets:insert(adventure_mine_role_log, Log),
                    Log
            end
    end.

%% 获取战斗锁
-spec get_lock(pos_integer(), pos_integer(), pos_integer()) -> #adventure_mine_fight_lock{}.
get_lock(GroupId, Floor, RoomId) ->
    case ets:lookup(adventure_mine_fight_lock, {GroupId, Floor, RoomId}) of
        [Lock] -> Lock;
        _ -> #adventure_mine_fight_lock{id = {GroupId, Floor, RoomId}}
    end.

%% 获取角色已布阵的英雄ID
-spec get_lock_partner_ids(role_id()) -> list().
get_lock_partner_ids(RoleId) ->
    case ets:lookup(adventure_mine_owned, RoleId) of
        [#adventure_mine_owned{list = List}] ->
            lists:flatten([Pos || #adventure_mine_owned_data{pos = Pos} <- List]);
        _ -> []
    end.

%% 获取角色已布阵的英雄ID（除开当前正在布阵的）
-spec get_lock_partner_ids_except(role_id(), pos_integer(), pos_integer()) -> list().
get_lock_partner_ids_except(RoleId, Floor, RoomId) ->
    case ets:lookup(adventure_mine_owned, RoleId) of
        [#adventure_mine_owned{list = List}] ->
            lists:flatten([Pos || #adventure_mine_owned_data{id = {FloorT, RoomIdT}, pos = Pos} <- List, {FloorT, RoomIdT} =/= {Floor, RoomId}]);
        _ -> []
    end.

%% 获取角色拥有矿脉的层
-spec get_owned_floor(role_id()) -> list().
get_owned_floor(RoleId) ->
    case ets:lookup(adventure_mine_owned, RoleId) of
        [#adventure_mine_owned{list = List}] ->
            list_util:filter_replicat([Floor || #adventure_mine_owned_data{id = {Floor, _}} <- List]);
        _ -> []
    end.

%% 获取自己的矿记录
get_mine_owned(RoleId) ->
    case ets:lookup(adventure_mine_owned, RoleId) of
        [Owned = #adventure_mine_owned{}] -> Owned;
        _ -> #adventure_mine_owned{id = RoleId}
    end.

%% 当前占领的矿脉数量
get_mine_owned_num(RoleId) ->
    #adventure_mine_owned{list = L} = get_mine_owned(RoleId),
    length(L).

%% 获取某个组的累计收益
get_mine_hook_group(GroupId) ->
    case ets:lookup(adventure_mine_group_hook, GroupId) of
        [GroupHook = #adventure_mine_group_hook{}] -> GroupHook;
        _ -> #adventure_mine_group_hook{group_id = GroupId}
    end.

%% 获取某个房间的收益
get_mine_hook_group(GroupId, Floor, RoomId) ->
    #adventure_mine_group_hook{list = List} =  get_mine_hook_group(GroupId),
    case lists:keyfind({Floor, RoomId}, #adventure_mine_hook.id, List) of
        Hook = #adventure_mine_hook{} -> Hook;
        _ -> #adventure_mine_hook{}
    end.

%% 获取某角色的冒险最大层
-spec get_max_floor(role_id()) -> pos_integer().
get_max_floor(RoleId = {_, SrvId}) ->
    case cluster_lib:call(SrvId, ets, lookup, [adventure_mine_floor_max, RoleId]) of
        [{RoleId, MaxFloor}] -> MaxFloor;
        _ ->
            ?ERR("~w在计算矿战收益时居然无法获得他的最大通关层", [RoleId]),
            0
    end.

%% 获取组的PID
get_zone_pid(RoleId) ->
    GroupId = get_group_id(RoleId),
    case ets:lookup(adventure_mine_zone, GroupId) of
        [{_, Pid}] -> Pid;
        _ -> undefined
    end.

%% 获取矿脉正在使用的神器
get_used_hallows(RoleId) ->
    GroupId = get_group_id(RoleId),
    #adventure_mine_owned{list = OwnedList} = get_mine_owned(RoleId),
    Fun = fun(#adventure_mine_owned_data{id = {Floor, RoomId}}, Acc) ->
            case get_adventure_mine_hole(GroupId, Floor, RoomId) of
                {ok, #adventure_mine_hole{hallows_id = HallowsId}} when HallowsId =/= 0->
                    [{Floor, RoomId, HallowsId} | Acc];
                _ ->
                    Acc
            end
        end,
    lists:foldl(Fun, [], OwnedList).

%%%%%%%%%%%%%%%%%%% 同名跨服调用接口 %%%%%%%%%%%%%%%%%%%%

%% 获取矿脉层数据
cluster_get_adventure_mine_floor_cli(GroupId, Floor) ->
    case adventure_mine_mgr:send_call(?MODULE, get_adventure_mine_floor_cli, [GroupId, Floor]) of
        {ok, CliL} -> {ok, CliL};
        _ -> false
    end.

%% 获取具体矿脉
cluster_get_adventure_mine_hole(GroupId, Floor, RoomId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_adventure_mine_hole, [GroupId, Floor, RoomId]) of
        {ok, Hole} -> {ok, Hole};
        _ -> false
    end.

%% 获取具体矿脉
cluster_get_group_id(RoleId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_group_id, [RoleId]) of
        GroupId when is_integer(GroupId) -> GroupId;
        _ -> 1
    end.

%% 获取角色已布阵的英雄ID
cluster_get_lock_partner_ids(RoleId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_lock_partner_ids, [RoleId]) of
        List when is_list(List) -> List;
        _ -> []
    end.

%% 获取角色已布阵的英雄ID（除去当前布阵）
cluster_get_lock_partner_ids_except(RoleId, Floor, RoomId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_lock_partner_ids_except, [RoleId, Floor, RoomId]) of
        List when is_list(List) -> List;
        _ -> []
    end.

%% 获取角色拥有矿脉的层
cluster_get_owned_floor(RoleId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_owned_floor, [RoleId]) of
        List when is_list(List) -> List;
        _ -> []
    end.

%% 获取自己的矿记录
cluster_get_mine_owned(RoleId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_mine_owned, [RoleId]) of
        Owned = #adventure_mine_owned{} -> Owned;
        _ -> #adventure_mine_owned{id = RoleId}
    end.

%% 当前占领的矿脉数量
cluster_get_mine_owned_num(RoleId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_mine_owned_num, [RoleId]) of
        NumT when is_integer(NumT) -> NumT;
        _ -> 0
    end.

%% 跨服获取某个组的累计收益
cluster_get_mine_hook_group(GroupId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_mine_hook_group, [GroupId]) of
        GroupHook = #adventure_mine_group_hook{} -> GroupHook;
        _ -> #adventure_mine_group_hook{group_id = GroupId}
    end.

%% 跨服获取某个房间收益
cluster_get_mine_hook_group(GroupId, Floor, RoomId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_mine_hook_group, [GroupId, Floor, RoomId]) of
        Hook = #adventure_mine_hook{} -> Hook;
        _ -> #adventure_mine_hook{}
    end.

%% 跨服获取某个Pid
cluster_get_zone_pid(RoleId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_zone_pid, [RoleId]) of
        Pid when is_pid(Pid) -> Pid;
        _ -> undefined
    end.

%% 获取角色已布阵的圣器ID
cluster_get_used_hallows(RoleId) ->
    case adventure_mine_mgr:send_call(?MODULE, get_used_hallows, [RoleId]) of
        List when is_list(List) -> List;
        _ -> []
    end.