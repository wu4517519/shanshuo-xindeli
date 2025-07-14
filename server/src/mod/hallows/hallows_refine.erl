%%----------------------------------------------------
%% 神器精炼
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(hallows_refine).
-export([
    gm_refine/3
    ,refine/2
]).
-include("common.hrl").
-include("role.hrl").
-include("hallows.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% @doc 神器精炼
gm_refine(Role  = #role{m_hallows = MH = #m_hallows{hallows_list = HallowsList}} , Id, NewRefineLev) ->
    case hallows:get_hallows(Role, Id) of
        Hallows = #hallows{step = Step} ->
            MaxLev = get_max_lev(Id),
            case MaxLev >= NewRefineLev of
                true ->
                    case hallows_refine_data:get_need_lev({Id, NewRefineLev}) of
                        NeedLev when is_integer(NeedLev) andalso Step >= NeedLev ->
                            NHallows = Hallows#hallows{refine_lev = NewRefineLev},
                            NHallowsList = lists:keystore(Id, #hallows.id, HallowsList, NHallows),
                            NRole1 =  Role#role{m_hallows = MH#m_hallows{hallows_list = NHallowsList}},
                            NewRole = role_trigger:fire(#evt_hallows_refine{lev = NewRefineLev}, NRole1),
                            sys_conn:pack_send(24135, {?true, <<>>, Id, NewRefineLev}),
                            {ok, NewRole};
                        NeedLev when is_integer(NeedLev) ->
                            {false, util:fbin(?T("神器强化至~w级才能继续精炼"), [NeedLev])};
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                _ ->
                    {false, ?T("超出最大精炼上限")}
            end;
        false ->
            {false, ?T("找不到该神器")}
    end.

%% @doc 神器精炼
-spec refine(#role{}, pos_integer()) -> {ok, #role{}, RefineLev::pos_integer(),  binary()} | {false, binary()}.
refine(Role, Id) ->
    case check_can_refine(Role, [role_lev, id, refine_lev, lev, expend], #{id => Id}) of
        {ok, Hallows = #hallows{refine_lev = RefineLev, step = Step}, Expend} ->
            Loss = format:val_to_loss(Expend, hallows_refine),
            case role_gain:do_notice(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                {ok, NRole = #role{m_hallows = MH = #m_hallows{hallows_list = HallowsList}}} ->
                    log:log_gain(Loss, Role, NRole, ?log_hallows_refine, util:fbin(?T("神器精炼:~w, 当前精炼等级:~w, 等级:~w"), [Id, RefineLev, Step])),
                    NRefineLev = RefineLev + 1,
                    NHallows = Hallows#hallows{refine_lev = NRefineLev},
                    NHallowsList = lists:keystore(Id, #hallows.id, HallowsList, NHallows),
                    NRole1 =  NRole#role{m_hallows = MH#m_hallows{hallows_list = NHallowsList}},
                    NewRole = role_trigger:fire(#evt_hallows_refine{lev = NRefineLev}, NRole1),
                    Msg = color:format({green, util:fbin(?T("神器技能伤害+~w"), [hallows_refine_data:get_add_dps({Id, NRefineLev}) - hallows_refine_data:get_add_dps({Id, RefineLev})])}),
                    {ok, NewRole, NRefineLev, Msg};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
check_can_refine(Role = #role{lev = Lev}, [role_lev | Other], Cache) ->
    NeedLev = hallows_refine_data:get_const(open_lev),
    case Lev >= NeedLev of
        true ->
            check_can_refine(Role, Other, Cache);
        _ ->
            {false, util:fbin(?T("角色~w才能进行神器精炼"), [NeedLev])}
    end;
check_can_refine(Role, [id | Other], Cache = #{id := Id}) ->
    case hallows:get_hallows(Role, Id) of
        Hallows = #hallows{} ->
            check_can_refine(Role, Other, Cache#{hallows => Hallows});
        _ ->
            {false, ?T("找不到该神器")}
    end;
check_can_refine(Role, [refine_lev | Other], Cache = #{hallows := #hallows{id = Id, refine_lev = Lev}}) ->
    MaxLev = get_max_lev(Id),
    case Lev >= MaxLev of
        true -> {false, ?T("已精炼至满级, 不能继续精炼")};
        _ -> check_can_refine(Role, Other, Cache)
    end;
check_can_refine(Role, [lev | Other], Cache = #{hallows := #hallows{id = Id, step = Lev, refine_lev = RefineLev}}) ->
    case hallows_refine_data:get_need_lev({Id, RefineLev + 1}) of
        NeedLev when is_integer(NeedLev) andalso Lev >= NeedLev ->
            check_can_refine(Role, Other, Cache);
        NeedLev when is_integer(NeedLev) ->
            {false, util:fbin(?T("神器强化至~w级才能继续精炼"), [NeedLev])};
        _ ->
            {false, ?T("参数错误")}
    end;
check_can_refine(_Role, [expend | _Other], #{hallows := Hallows = #hallows{id = Id, refine_lev = RefineLev}}) ->
    case hallows_refine_data:get_expend({Id, RefineLev + 1}) of
        Expend when is_list(Expend) ->
            {ok, Hallows, lists:reverse(Expend)};
        _ ->
            {false, ?T("已精炼至满级")}
    end;
check_can_refine(_Role, Steps, Cache) ->
    ?ERR("错误的神器精炼流程~w,  ~w", [Steps, Cache]),
    {false, ?T("参数错误2")}.

get_max_lev(Id) ->
    case hallows_refine_data:get_max_lev(Id) of
        Levs = [_|_] -> lists:max(Levs);
        _ -> 0
    end.

