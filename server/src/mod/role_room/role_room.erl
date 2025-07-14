%%----------------------------------------------------
%% 角色个人空间
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_room).
-export([
    init/0
    ,set_city/2
    ,set_fanse/2
    ,is_fanse/2
    ,get_ranks/1
]).
-include("common.hrl").
-include("role.hrl").
-include("role_room.hrl").
-include("var.hrl").
-include("rank.hrl").

%% @doc 初始化
init() -> #m_room{}.

%% @doc 获取排行榜
-spec get_ranks(#role{}) -> {pos_integer(), list()}.
get_ranks(#role{id = RoleId}) ->
    List = get_rank_list(1, 50, []),
    MyRank = case lists:keyfind(RoleId, #room_rank_info.id, List) of
                 #room_rank_info{rank = Rank} when Rank > 0 -> Rank;
                 _ -> 0
             end,
    {MyRank, List}.
get_rank_list(Start, Num, L) when Start > Num -> lists:reverse(L);
get_rank_list(Start, Num, L) ->
    case catch ets:lookup(room_rank_info, Start) of
        [Info = #room_rank_info{} | _] -> get_rank_list(Start + 1, Num, [Info | L]);
        _ -> lists:reverse(L)
    end.

%% @doc 设置城市信息
-spec set_city(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
set_city(Role = #role{m_room = MRoom}, CityId) ->
    CityIds = role_career_data:get_city_ids(),
    case lists:member(CityId, CityIds) of
        true ->
            NMRoom = MRoom#m_room{city_id = CityId},
            NRole = Role#role{m_room = NMRoom},
            {ok, NRole};
        _ ->
            ?ERR("[~ts] 设置城市信息错误，未知的城市id:~w", [Role#role.name, CityId]),
            {false, ?T("参数错误, 未知的城市id")}
    end.

%% @doc 关注/取消关注
-spec set_fanse(#role{}, role_id()) -> {ok, #role{}} | {false, binary()}.
set_fanse(Role = #role{id = RoleId, name = RoleName, lev = Lev, m_room = MRoom = #m_room{fanse_list = L}}, TarRoleId) ->
    LimitLev = role_career_data:get_const(fan_like_levlimit),
    case role_misc:check_cd(rpc_25801, 1000) of
        true when Lev >= LimitLev->
            case role_robot:get_role(TarRoleId) of
                {ok, #role_robot{lev = TarLev}} when TarLev >= LimitLev ->
                    case lists:member(TarRoleId, L) of
                        true ->
                            do_add_fanse(TarRoleId, RoleId, RoleName, -1),
                            NL = lists:delete(TarRoleId, L),
                            NRole = Role#role{m_room = MRoom#m_room{fanse_list = NL}},
                            notice:alert(?T("取消关注成功")),
                            {ok, NRole, ?false};
                        false ->
                            do_add_fanse(TarRoleId, RoleId, RoleName, 1),
                            NL = [TarRoleId | L],
                            NRole = Role#role{m_room = MRoom#m_room{fanse_list = NL}},
                            notice:alert(?T("关注成功")),
                            NoticeList = util:get(set_fanse_notice_list, []),
                            case lists:member(TarRoleId, NoticeList) of
                                false ->  %% 防止被恶意刷飘字
                                    put(set_fanse_notice_list, [TarRoleId | NoticeList]),
                                    notice:alert(TarRoleId, util:fbin(?T("~ts关注了您"), [color:format({name, RoleId, RoleName})]));
                                _ ->
                                    skip
                            end,
                            {ok, NRole, ?true}
                    end;
                {ok, #role_robot{}} ->
                    {false, util:fbin(?T("对方不足~w级，无法关注"), [LimitLev]), 0};
                _ ->
                    {false, ?T("找不到对方数据"), 0}
            end;
        true -> {false, util:fbin(?T("~w级后才能关注"), [LimitLev]), 0};
        _ ->
            {false, ?T("点击太快"), 0}
    end.

%% 增加粉丝关注数量
do_add_fanse(RoleId = {_, Sid}, TarRoleId, TarRoleName, Num) ->
    cluster_lib:cast(Sid, role_room_mgr, info, [{add_fans, RoleId, TarRoleId, TarRoleName, Num}]).

%% @doc 是否已关注
-spec is_fanse(#role{}, role_id()) -> true | false.
is_fanse(#role{m_room = #m_room{fanse_list = L}}, TarRoleId) ->
    lists:member(TarRoleId, L).