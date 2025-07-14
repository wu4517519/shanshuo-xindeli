%%----------------------------------------------------
%% 个人空间荣誉
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_room_honor).
-export([
    add_honor/2
    ,get_honor/2
    ,set_honor/3
]).
-include("common.hrl").
-include("role.hrl").
-include("role_room.hrl").

%% @doc 激活徽章处理
-spec add_honor(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
add_honor(Role = #role{m_room = MR = #m_room{honor_badges = Honors, honor_point = HonorPoint}}, BaseId) ->
    NewBadges = #room_honor_badges{id = BaseId, time = date:unixtime()},
    NHonors = lists:keystore(BaseId, #room_honor_badges.id, Honors, NewBadges),
    NHonorPoint = HonorPoint + room_feat_data:get_point(BaseId),
    NRole = Role#role{m_room = MR#m_room{honor_badges = NHonors, honor_point = NHonorPoint}},
    role_robot:sync_role(NRole),
    sys_conn:pack_send(25807, {BaseId}),
    {ok, NRole}.

%% @doc 获取所有徽章
-spec get_honor(#role{}, pos_integer()) -> {pos_integer(), list(), list()}.
get_honor(#role{id = Id, m_room = #m_room{use_badges = UseList, honor_badges = Honors, honor_point = HonorPoint}}, Id) ->
    {HonorPoint, Honors, UseList};
get_honor(_Role, Id) ->
    case role_robot:get_role(Id) of
        {ok, #role_robot{honor_badges = Honors, honor_point = HonorPoint, use_badges = UseList}} ->
            {HonorPoint, Honors, UseList};
        _ ->
            {0, [], []}
    end.

%% @doc 设置徽章处理
-spec set_honor(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
set_honor(Role = #role{m_room = MR = #m_room{use_badges = UseBadges}}, Pos, 0) ->
    NUseBadges = lists:keydelete(Pos, 1, UseBadges),
    {ok, Role#role{m_room = MR#m_room{use_badges = NUseBadges}}};
set_honor(Role = #role{m_room = MR = #m_room{honor_badges = Honors, use_badges = UseBadges}}, Pos, BaseId) ->
    case lists:member(Pos, ?room_badges_all_pos) of
        true ->
            case lists:keymember(BaseId, #room_honor_badges.id, Honors) of
                true ->
                    case lists:keymember(BaseId, 2, UseBadges) of
                        true ->
                            {false, ?T("该徽章已设置")};
                        _ ->
                            NUseBadges = lists:keystore(Pos, 1, UseBadges, {Pos, BaseId}),
                            NRole = Role#role{m_room = MR#m_room{use_badges = NUseBadges}},
                            role_robot:sync_role(NRole),
                            {ok, NRole}
                    end;
                _ ->
                    {false, ?T("该徽章未激活")}
            end;
        _ ->
            ?ERR("个人空间荣誉徽章设置，客户端参数异常:~w", [{Pos, BaseId}]),
            {false, ?T("参数错误")}
    end.
