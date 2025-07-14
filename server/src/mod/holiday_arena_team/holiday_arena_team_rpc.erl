%%----------------------------------------------------
%%  活动组队竞技场
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_arena_team_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("holiday_arena_team.hrl").
-include("var.hrl").

%% 获取活动组队竞技场状态信息
handle(29000, {}, Role) ->
    {ok, NRole} = holiday_arena_team_lib:push_base(Role),
    {ok, NRole};

%% 搜索玩家
handle(29001, {Name}, Role) ->
    holiday_arena_team_lib:search(Role, Name),
    ok;

%% 邀请入队
handle(29002, {Rid, Sid}, Role) ->
    case holiday_arena_team_lib:invite(Role, {Rid, Sid}) of
        {false, Msg} ->
            {reply, {?false, Msg, Rid, Sid}};
        {ok, NRole} ->
            {reply,  {?true, ?T("邀请成功，请等待对方同意"), Rid, Sid}, NRole}
    end;

%% 获取邀请列表
handle(29003, {}, Role) ->
    holiday_arena_team_lib:get_invite(Role),
    ok;
%%    L = holiday_arena_team_lib:get_invite(Role),
%%    {reply, {L}};

%% 回应邀请入队信息
handle(29004, {Rid, Sid, Type}, Role) ->
    holiday_arena_team_lib:apply_invite(Role, {Rid, Sid}, Type),
    ok;

%% 一键清除邀请列表
handle(29005, {}, Role) ->
    holiday_arena_team_lib:clear_invite(Role),
    {reply, {?true, <<>>}};

%% 退队
handle(29006, {}, Role) ->
    case holiday_arena_team_lib:quit_team(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            ok
    end;

%% 移交队长
handle(29007, {Rid, Sid}, Role) ->
    case holiday_arena_team_lib:team_change_leader(Role, {Rid, Sid}) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            ok
    end;

%% 获取推荐玩家
handle(29008, {}, Role) ->
    holiday_arena_team_lib:get_recommend_list(Role),
    ok;

%% 查看好友列表
handle(29009, {}, Role) ->
    holiday_arena_team_lib:get_friend_list(Role),
    ok;

%% 获取已申请列表
handle(29010, {}, Role) ->
    L = holiday_arena_team_lib:invite_join_list(Role),
    {reply, {L}};

%% 匹配对手信息
handle(29016, {}, Role) ->
    holiday_arena_team_lib:match(Role),
    ok;

%% 匹配对手信息
handle(29017, {}, Role) ->
    case holiday_arena_team_lib:ref_match(Role) of
        {ok, NRole} -> {ok, NRole};
        _ -> {ok, Role}
    end;

%% 确认对手
handle(29018, {}, Role) ->
    {ok, NRole} = holiday_arena_team_lib:match_confirm(Role),
    {ok, NRole};

%% 发起战斗
handle(29019, {PosInfo}, Role) ->
    case holiday_arena_team_lib:combat(Role, [{{Rid, Sid}, Pos} || {Rid, Sid, Pos} <- PosInfo]) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            {reply, {?false, ?T("发起战斗失败")}}
    end;

%% 发起战斗
handle(29022, {PosInfo}, Role) ->
    NRole = holiday_arena_team_lib:combat_pos_info_cache(Role, [{{Rid, Sid}, Pos} || {Rid, Sid, Pos} <- PosInfo]),
    {ok, NRole};

%% 获取排行榜
handle(29025, {StartNum, EndNum}, Role) ->
    holiday_arena_team_lib:get_rank(Role, StartNum, EndNum),
    ok;

%% 日志数据
handle(29026, {}, Role = #role{id = RoleId}) ->
    #role_holiday_arena_team_log{list = L} = holiday_arena_team_db:get_role_log(RoleId),
    PutLogId =
    case L of
        [#holiday_arena_team_log{id = LogId} | _] -> LogId;
        _ -> 0
    end,
    NRole = var:set_var(Role, other, ?var_other_arena_best_rank, PutLogId),
    {reply, {L}};

%% 日志详情
handle(29027, {Id}, #role{id = RoleId}) ->
    #role_holiday_arena_team_log{list = L} = holiday_arena_team_db:get_role_log(RoleId),
    case lists:keyfind(Id, #holiday_arena_team_log.id, L) of
        #holiday_arena_team_log{replay_list = List} ->
            {reply, {Id, List}};
        _ ->
            {reply, {Id, []}}
    end;

%% 请求日志红点情况
handle(29028, {}, #role{}) ->
    Point = util:get(holiday_arena_team_log_point, ?false),
    {reply, {Point}};

%% 购买挑战次数
handle(29030, {}, Role) ->
    case holiday_arena_team_lib:buy_count(Role) of
        {ok, NRole, Count, BuyCount} ->
            {reply, {?true, <<>>, Count, BuyCount}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0}};
        _ ->
            {reply, {?false, ?T("购买失败"), 0, 0}}
    end;

%% 领取段位奖励
handle(29031, {AwardId}, Role) ->
    case holiday_arena_team_lib:get_lev_award(Role, AwardId) of
        {ok, NRole, NewAwardList} ->
            {reply, {?true, <<>>, AwardId, NewAwardList}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, AwardId, []}};
        _ ->
            {reply, {?false, ?T("领取奖励失败"), AwardId, []}}
    end;

%% 进入场景
handle(29035, {}, Role) ->
    NewRole = holiday_arena_team_lib:enter(Role),
    {ok, NewRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
