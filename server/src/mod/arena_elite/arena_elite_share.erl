%%----------------------------------------------------
%% 精英赛分享
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_share).
-export([
    share/2
    ,look_share/3
    ,look_log/2
]).
-include("common.hrl").
-include("role.hrl").
-include("say.hrl").
-include("arena_elite.hrl").

%% 英雄分享
-spec share(#role{}, pos_integer()) -> ok.
share(Role = #role{lev = Lev, id = {_, Sid}, m_arena_elite = #m_arena_elite{period = Period, log = Log}}, Channel) ->
    LimitLev = arena_elite_data:get_constant(open_person_lev_limit),
    case Lev >= LimitLev of
        false -> {false, ?T("等级不足10级")};
        _ ->
            Data = [to_push_log(Role, LogT) || LogT <- Log],
            ShareId = say_mgr:add_cache(Data),
            Msg = util:format_ex(?T("我分享了精英段位赛中的傲人战绩，求膜拜！~s"),
                [color:format({arena_elite_share, {Period, ShareId, Sid}})]),
            case say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg}) of
                {false, Msg1} -> {false, Msg1};
                {false, Msg2, _} -> {false, Msg2};
                _ -> ok
            end
    end.

%% 查看分享的精英赛记录信息
-spec look_share(binary(), pos_integer(), pos_integer()) -> ok.
look_share(SrvId, Id, Period) ->
    case cluster_lib:call(SrvId, say_mgr, get_cache, [Id]) of
        {ok, {_,_,_,_,_}} ->
            notice:alert(?T("分享已过期")),
            ok;
        {ok, Data} ->
            {_, MvpBid, MyScore, MyEliteLev, Log, UseSkin} = list_util:keyfind(Period, 1, Data, {Period, 0, 1000, 1, #m_arena_elite_log{period = Period}, 0}),
            role:pack_send(24942, {Id, SrvId, MvpBid, MyScore, MyEliteLev, Log, UseSkin});
        _ ->
            notice:alert(?T("分享已过期")),
            ok
    end.

%% 查看精英赛记录
-spec look_log(binary(), pos_integer()) -> ok.
look_log(Role = #role{m_arena_elite = #m_arena_elite{log = Data}}, Period) ->
    Log = list_util:keyfind(Period, #m_arena_elite_log.period, Data, #m_arena_elite_log{period = Period}),
    {_, MvpBid, MyScore, MyEliteLev, _, UseSkin} = to_push_log(Role, Log),
    role:pack_send(24940, {MvpBid, MyScore, MyEliteLev, Log, UseSkin}).

to_push_log(Role = #role{id = RoleId, m_arena_elite = #m_arena_elite{period = MyPeriod, lev = EliteLev, score = Score}}, Log = #m_arena_elite_log{period = Period, mvp_info = MvpInfo}) ->
    {MyEliteLev, MyScore} = case Period == MyPeriod orelse Period == 0 of
                                true -> {EliteLev, arena_elite_data:get_all_score(EliteLev) + Score};
                                _ ->
                                    case ets:lookup(arena_elite_other, hallows_award) of
                                        [{_, Ranks, _}] ->
                                            case lists:keyfind(RoleId, 1, Ranks) of
                                                {_, _, OldLev, OldScore} -> {OldLev, OldScore};
                                                _ ->
                                                    case catch ets:lookup(arena_elite_hallows_award, RoleId) of
                                                        [{_, _, OldLev, OldScore} | _] -> {OldLev, OldScore};
                                                        _ ->
                                                            {1, 1000}
                                                    end
                                            end;
                                        _ ->
                                            {1, 1000}
                                    end
                            end,
    MvpBid = case list_util:keyresort(2, MvpInfo) of
                 [{Bid, _} | _] -> Bid;
                 _ -> 0
             end,
    UseSkin = partner_skin:get_use_skin_by_bid(Role, MvpBid),
    {Period, MvpBid, MyScore, MyEliteLev, Log, UseSkin}.
