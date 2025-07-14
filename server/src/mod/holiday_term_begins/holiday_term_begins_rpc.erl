%%----------------------------------------------------
%% 开学副本
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_term_begins_rpc).
-export([handle/3]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_term_begins.hrl").

%% 获取开学副本基础数据
handle(26700, {}, Role) ->
    holiday_term_begins:push(Role),
    ok;

%% 获取开学副本基础数据（第一个页面）
handle(26711, {}, Role) ->
    holiday_term_begins:push_base(Role),
    ok;

%% 购买挑战次数
handle(26701, {}, Role) ->
    case holiday_term_begins:buy_fight_count(Role) of
        {false, Msg, Count, BuyCount} ->
            {reply, {?false, Msg, Count, BuyCount}};
        {ok, NewRole, Count, BuyCount} ->
            {reply, {?true, <<>>, Count, BuyCount}, NewRole}
    end;

%% 挑战活动boss
handle(26702, {}, Role) ->
    case role_misc:check_cd(rpc_26702, 2000) of
        false ->
            {reply, {?false, ?T("操作过频繁")}};
        true ->
            case holiday_term_begins:combat(Role) of
                {false, Msg} ->
                    {reply, {?false, Msg}};
                {ok, NRole} ->
                    {reply, {?true, <<>>}, NRole}
            end
    end;

%% 提交试卷
handle(26704, {Num}, Role) ->
    case holiday_term_begins:commit_paper(Role, Num) of
        {ok, NewRole, Count} ->
            {reply, {?true, <<>>, Count}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0}}
    end;

%% 试卷收集进度信息
handle(26705, {}, Role) ->
    holiday_term_begins:paper_rate(Role),
    ok;

%% 领取试卷提交奖励
handle(26706, {Id}, Role) ->
    case holiday_term_begins:get_paper_award(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 挑战活动boss
handle(26707, {}, Role) ->
    case role_misc:check_cd(rpc_26707, 2000) of
        false ->
            {reply, {?false, ?T("操作过频繁")}};
        true ->
            case holiday_term_begins_boss:combat(Role) of
                {false, Msg} ->
                    {reply, {?false, Msg}};
                {ok, NRole} ->
                    {reply, {?true, <<>>}, NRole}
            end
    end;

%% 扫荡
handle(26709, {}, Role) ->
    role:send_buff_begin(),
    case holiday_term_begins_boss:auto_combat(Role) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole}
    end;

%% 获取排行榜信息
handle(26710, {}, #role{id = RoleId}) ->
    L = holiday_term_begins_boss:cluster_list_rank(100),
    MaxRank0 = holiday_term_begins_boss:cluster_max_rank(),
    MaxRank = max(MaxRank0, 100),
    case holiday_term_begins_boss:cluster_get_role(RoleId) of
        {ok, #holiday_term_begins_boss_rank_role{rank = MyRank, all_dps = AllDps}} ->
            RankPer = util:uceil((MyRank * 100)/ MaxRank),
            NextDps = case [MaxRangeRankT || {_, MaxRangeRankT} <- holiday_term_begins_data:all_rank(), MaxRangeRankT < RankPer] of
                          [MaxRangeRank | _] ->
                              NextRank = util:ufloor(MaxRank * MaxRangeRank / 100),
                              NextAllDps = holiday_term_begins_boss:cluster_rank_dps(NextRank),
                              max(1, NextAllDps - AllDps);
                          _ -> 0
                      end,
            {reply, {MyRank, AllDps, RankPer, NextDps, L}};
        _ ->
            NextDps = case holiday_term_begins_data:all_rank() of
                          [{_, MaxRangeRank} | _] ->
                              NextRank = util:ufloor(MaxRank * MaxRangeRank / 100),
                              NextAllDps = holiday_term_begins_boss:cluster_rank_dps(NextRank),
                              max(1, NextAllDps);
                          _ -> 0
                      end,
            {reply, {0, 0, 0, NextDps, L}}
    end;

%% 购买准考证
handle(26712, {Num, Flag}, Role) ->
    role:send_buff_begin(),
    case holiday_term_begins_boss:buy(Role, Num) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg, Flag}};
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, Flag}, NewRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
