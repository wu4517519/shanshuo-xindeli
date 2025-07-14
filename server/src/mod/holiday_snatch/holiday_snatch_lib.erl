%%----------------------------------------------------
%% 勇者夺宝
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_snatch_lib).
-export([
    init/0
    ,login/1
    ,info/1
    ,buy/3
    ,fire/0
    ,get_win_info_pos/2
    ,get_all_log/0
    ,get_role_log/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_snatch.hrl").
-include("gain.hrl").
-include("log.hrl").

%% @doc 初始化
init() -> #m_holiday_snatch{}.

%% @doc 登录
login(Role = #role{m_holiday_snatch = HS = #m_holiday_snatch{camp_id = CampId}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3029_snatch, ?hd_93029_snatch, ?hd_993029_snatch]) of
        #holiday{camp_id = CampId} ->
            {ok, Role};
        #holiday{camp_id = CampId2} ->
            OldData = util:if_true(CampId == 0, [], [HS]),
            NHS = #m_holiday_snatch{camp_id = CampId2, old_data = OldData},
            NRole = Role#role{m_holiday_snatch = NHS},
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

to_push_info(_Role, [], L) -> L;
to_push_info(Role = #role{m_holiday_snatch = #m_holiday_snatch{buy_log = BuyLogs}}, [Info = #holiday_snatch_info{pos = Pos, round = Round, ext = Ext} | List], L) ->
    BuyNum = case lists:keyfind({Pos, Round}, 1, BuyLogs) of
                  {_, _, T} -> length(T);
                  _ -> 0
              end,
    PushInfo = Info#holiday_snatch_info{ext = [{?holiday_snatch_info_ext_role_buy_num, BuyNum} | Ext]},
    to_push_info(Role, List, [PushInfo | L]).

%% @doc 请求夺宝基本信息
-spec info(#role{}) -> ok.
info(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3029_snatch, ?hd_93029_snatch, ?hd_993029_snatch]) of
        #holiday{} ->
            {StateName, Ts, TimeOut} = sys_env:get(holiday_snatch_state),
            State = util:if_true(StateName == open, ?true, ?false),
            List = holiday_snatch_mgr:get_info(),
            PushInfo = to_push_info(Role, List, []),
            StateTime = (Ts + TimeOut) div 1000,
            Logs = holiday_snatch_mgr:get_log(),
            PushLogT = case length(Logs) =< 3 of
                          true -> Logs;
                          _ ->
                              {T, _} = lists:split(3, Logs),
                              T
                      end,
            PushLog = [to_push_log(Log) || Log <- PushLogT],
            sys_conn:pack_send(25700, {State, StateTime, PushInfo, PushLog});
        _ ->
%%            notice:alert(?T("活动未开启"))
            ok
    end,
    ok.

%% @doc 夺宝购买
buy(Role = #role{id = RoleId, name = Name, lev = Lev, face_id = FaceId, m_holiday_snatch = M = #m_holiday_snatch{buy_log = BuyLogs}}, Pos, Num) ->
    case check_can_buy(Role) of
        ok ->
            List = holiday_snatch_mgr:get_info(),
            case lists:keyfind(Pos, #holiday_snatch_info.pos, List) of
                #holiday_snatch_info{id = Id, round = Round} ->
                    Expend = holiday_snatch_data:get_expend(Id),
                    Loss = format:val_to_loss([{K, V * Num} || {K, V} <- Expend], holiday_snatch_buy),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            Pid = sys_env:get(holiday_snatch_pid),
                            case catch gen_server:call(Pid, {sync_role_buy, #{role_id => RoleId, name => Name, pos => Pos, lev => Lev, face_id => FaceId, num => Num}}, 5000) of
                                {true, NumList} ->
                                    log:log_gain(Loss, Role, NRole, ?LS("运营活动_一元夺宝"), util:fbin("位置:~w 数量:~w", [Pos, Num])),
                                    NewBuyLogs =
                                        case lists:keyfind({Pos, Round}, 1, BuyLogs) of
                                            {{Pos, Round}, _, OldNum} ->
                                                lists:keystore({Pos, Round}, 1, BuyLogs, {{Pos, Round}, Id, NumList ++ OldNum});
                                            _ ->
                                                [{{Pos, Round}, Id, NumList} | BuyLogs]
                                        end,
                                    {ok, NRole#role{m_holiday_snatch = M#m_holiday_snatch{buy_log = NewBuyLogs}}};
                                {false, Msg} ->
                                    {false, Msg};
                                _ERR ->
                                    ?ERR("勇者夺宝购买同步消息返回错误:~w", [_ERR]),
                                    {false, ?T("参数错误2")}
                            end;
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("参数错误")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

check_can_buy(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3029_snatch, ?hd_93029_snatch, ?hd_993029_snatch]) of
        #holiday{} ->
            case sys_env:get(holiday_snatch_state) of
                {open, _, _} ->
                    ok;
                _ ->
                    {false, ?T("活动未到开启时间")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 已开奖二级面板日志数据
-spec get_win_info_pos(#role{}, pos_integer()) -> ok.
get_win_info_pos(#role{m_holiday_snatch = #m_holiday_snatch{buy_log = BuyLogs}}, Pos) ->
    List = holiday_snatch_mgr:get_info(),
    case lists:keyfind(Pos, #holiday_snatch_info.pos, List) of
        #holiday_snatch_info{id = Id, round = Round, state = State, win_num = WinNum, win_role_info = WinRoleInfo}
            when State == ?holiday_snatch_info_state_2 orelse State == ?holiday_snatch_info_state_3->
            BuyNums = case lists:keyfind({Pos, Round}, 1, BuyLogs) of
                          {_, _, L} -> L;
                          _ -> []
                      end,
            RoleId = maps:get(role_id, WinRoleInfo, {0, <<>>}),
            Name = maps:get(name, WinRoleInfo, <<>>),
            FaceId = maps:get(face_id, WinRoleInfo, 0),
            Lev = maps:get(lev, WinRoleInfo, 1),
            IsWin = util:if_true(lists:member(WinNum, BuyNums), ?true, ?false),
            sys_conn:pack_send(25702, {IsWin, WinNum, RoleId, Name, FaceId, Lev, Id, BuyNums}),
            ok;
        _ ->
            sys_conn:pack_send(25702, {?false, 0, {0, <<>>}, <<>>, 0, 1, 0, []}),
            ok
    end.

%% @doc 已开奖二级面板日志数据
-spec get_role_log(#role{}) -> ok.
get_role_log(#role{m_holiday_snatch = #m_holiday_snatch{buy_log = BuyLogs}}) ->
    Infos = holiday_snatch_mgr:get_info(),
    Logs = holiday_snatch_mgr:get_log(),
    Fun = fun({{Pos, Round}, Id, BuyNums}, Acc) ->
        case lists:keyfind({Pos, Round}, #holiday_snatch_log.log_id, Logs) of
            #holiday_snatch_log{win_num = WinNum, time = Time, award_name = AwardName, award = Award} ->
                IsWin = util:if_true(lists:member(WinNum, BuyNums), ?true, ?false),
                [{IsWin, WinNum, BuyNums, Time, AwardName, Award} | Acc];
            _ ->
                AwardName = holiday_snatch_data:get_award_name(Id),
                Award = holiday_snatch_data:get_award(Id),

                case lists:keyfind(Pos, #holiday_snatch_info.pos, Infos) of
                    #holiday_snatch_info{round = Round} ->
                        [{?false, 0, BuyNums, 0, AwardName, Award} | Acc];
                    _ ->
                        [{?false, 1, BuyNums, 0, AwardName, Award} | Acc]
                end
        end
    end,
    PushList = lists:sublist( lists:foldl(Fun, [], BuyLogs), 30),
    sys_conn:pack_send(25704, {PushList}).

%% @doc 请求所有日志信息
-spec get_all_log() -> ok.
get_all_log() ->
    Logs = lists:sublist(holiday_snatch_mgr:get_log(), 30),
    PushLogs = [to_push_log(Log) || Log <- Logs],
    sys_conn:pack_send(25703, {PushLogs}).
to_push_log(#holiday_snatch_log{win_role_info = WinRoleInfo, join_num = JoinNum,
    max_num = MaxNum, time = Time, award_name = AwardName, award = Award}) ->
    WinName = maps:get(name, WinRoleInfo, <<>>),
    {WinName, JoinNum, MaxNum, Time, AwardName, Award}.

%% @doc 是否广播活动开启/关闭
fire() ->
    case holiday_lib:get_open_holiday([?hd_3029_snatch, ?hd_93029_snatch, ?hd_993029_snatch]) of
        #holiday{camp_id = CampId} ->
            Sid = sys_lib:srv_id(),
            case lists:member(Sid, [<<"dev_1">>, <<"symlf_1">>, <<"release2_2">>, <<"symlf_7">>]) of
                true ->
                    big_world_lib:cast(center, c_holiday_snatch_mgr, info, [{holiday_reset, CampId}]),
                    case big_world_lib:center_node() == cluster_lib:center_node() of
                        true -> ok;
                        _ ->
                            cluster_lib:cast(center, c_holiday_snatch_mgr, info, [{holiday_reset, CampId}])
                    end,
                    ok;
                _ ->
                    ok
            end;
        _ ->
            ok
    end.
