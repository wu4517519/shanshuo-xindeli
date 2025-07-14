%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 伙伴招募
%%% @end
%%% Created :  14 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(recruit_convert).

%% API
-export([
    convert/3,
    push_info/1,
    gm_test_refresh/4
]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("recruit.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("timer.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("trigger.hrl").

%%
-spec convert(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()} | {false, binary(), #role{}}.
convert(Role = #role{m_recruit = MRecruit = #m_recruit{convert_state = State}}, _, 0) ->  %% 取消保存
    NRole = case State of
        [{PartnerId, NewBid} | _] ->
            log:save(partner_convert, {Role, util:fbin("取消置换, 【英雄Id:~w，NewBid:~w】", [PartnerId, NewBid])}),
            case partner:lock(Role, PartnerId, ?partner_lock_type_2, 0) of
                {ok, NRoleT} -> NRoleT;
                _ -> Role
            end;
        _ -> Role
    end,
    {ok, NRole#role{m_recruit = MRecruit#m_recruit{convert_state = []}}};
convert(Role = #role{id = RoleId, m_recruit = #m_recruit{convert_state = State}}, PartnerId, 1) -> %% 置换
    case State of
        [_ | _] ->
            {false, ?T("当前无法进行置换")};
        _ ->
            case partner_lib:get_partner(Role, PartnerId) of
                #partner{camp_type = Type, bid = OldBid, star = Star} when Star =:= 4 orelse Star =:= 5 ->
                    case lists:member(Type, ?recruit_high_const_hero_change) of
                        true ->
                            case check_ids(Role, PartnerId, ?partner_lock_type_1) of
                                true ->
                                    LossItems = util:if_true(Star =:= 4, ?recruit_high_const_hero_change4, ?recruit_high_const_hero_change5),
                                    Loss = format:val_to_loss(LossItems, hero_convert),
                                    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg};
                                        {ok, NRole, _} ->
                                            RandClassL = recruit_high_data:rand_convert_class({Type, Star}),
                                            {ClassId, _} = util:rand_list(RandClassL, 2),
                                            RandList = recruit_high_data:convert_group_items(ClassId),
                                            LimitInfo = limit_info({RoleId, Type}),
                                            Stats = stats(Type, Role),
                                            DrawTimes = maps:get(draw_times, Stats, 0),
                                            CurDrawTimes = DrawTimes + 1,
                                            Args = #{class_id => ClassId, cur_times => CurDrawTimes, limit_info => LimitInfo, old_bid => OldBid},
                                            Steps = [must_not_in_m_times, hit_must_not_after_m_times, weight],
                                            case convert_steps(Steps, RandList, NRole, Args) of
                                                {ok, #{new_bid := NewBid, convert_id := ConvertId}} ->
                                                    NStats = Stats#{draw_times => CurDrawTimes},
                                                    NConvertState = [{PartnerId, NewBid}],
                                                    NRole1 = update_stats(Type, NStats, NConvertState, NRole),
                                                    NewRole = case partner:lock(NRole1, PartnerId, ?partner_lock_type_2, 1) of
                                                                {ok, NRoleT} -> NRoleT;
                                                                _ -> NRole1
                                                            end,
                                                    NewLimitInfo = update_limit_info(ConvertId, CurDrawTimes, LimitInfo),
                                                    recruit_mgr:save(NewLimitInfo),
                                                    log:log_gain(Loss, Role, NewRole, ?log_recruit_convert, util:fbin("置换[原英雄id:~w, old:~w, new:~w]", [PartnerId, OldBid, NewBid])),
                                                    NewRole1 = role_trigger:fire([#evt_recruit_convert{}], NewRole),
                                                    {ok, NewRole1};
                                                {false, Msg} -> {false, Msg}
                                            end
                                    end;
                                {false, Msg} ->
                                    {false, Msg}
                            end;
                        _ ->
                            {false, ?T("该阵营的英雄无法置换")}
                    end;
                #partner{} ->
                    {false, ?T("该星级的英雄无法置换")};
                _ ->
                    {false, ?T("转换的英雄不存在")}
            end
    end;
convert(Role = #role{m_recruit = MRecruit = #m_recruit{convert_state = State}}, _, 2) ->
    case State of
        [{OldId, NewBid} | _] ->
            case check_ids(Role, OldId, ?partner_lock_type_1) of
                true ->
                    case partner_lib:get_partner(Role, OldId) of
                        #partner{end_time = EndTime} when EndTime =/= 0 ->
                            {false, ?T("赋能英雄无法置换")};
                        P = #partner{} ->
                            case partner:convert_partner(Role, P, NewBid) of
                                {ok, NRole} ->
                                    NRole1 = NRole#role{m_recruit = MRecruit#m_recruit{convert_state = []}},
                                    NewRole = case partner:lock(NRole1, OldId, ?partner_lock_type_2, 0) of
                                                  {ok, NRoleT} -> NRoleT;
                                                  _ -> NRole1
                                              end,
                                    {ok, NewRole};
                                {false, Msg} ->
                                    {false, Msg}
                            end;
                        _ ->
                            NRole = Role#role{m_recruit = MRecruit#m_recruit{convert_state = []}},
                            ?INFO("【~ts】转换的英雄【~w】【~w】已不存在", [Role#role.name, OldId, NewBid]),
                            {false, ?T("转换的英雄已不存在"), NRole}
                    end;
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("没有可保存的置换")}
    end;
convert(Role, PartnerId, Action) ->
    ?ERR("~ts发送奇怪的数据~w ~w", [Role#role.name, PartnerId, Action]),
    {false, ?T("奇怪的操作")}.

%% 检查英雄是否可置换
check_ids(Role, PartnerId, LockTypes) ->
    case partner:is_lock(Role, PartnerId, LockTypes) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case partner:check_formation_id(Role, [PartnerId]) of
                {false, Msg} -> {false, Msg};
                _ -> true
            end
    end.

%% @doc 指定卡池的随机过程信息
stats(Type, #role{m_recruit = #m_recruit{convert_list = List}}) ->
    case lists:keyfind(Type, #recruit_info.group_id, List) of
        #recruit_info{stats = Stats} -> Stats;
        _ ->                   % 使用的Key最好都在这里初始化
            #{
                draw_times => 0                  % 历史总召唤次数
            }
    end.

%% @doc 召唤限制信息
limit_info(Key) ->
    case recruit_mgr:lookup(Key) of
        {ok, Info = #recruit_limit{}} -> Info;
        _ ->                                    % 使用的Key最好都在这里初始化
            Info = #{
                last_hit_n => 0                 % 上次被抽中时，draw_times的次数
            },
            #recruit_limit{key = Key, info = Info}
    end.

%% @doc 更新指定卡池的随机过程信息
update_stats(Type, Stats, ConvertState, Role = #role{m_recruit = MRecruit = #m_recruit{convert_list = List}}) ->
    case lists:keyfind(Type, #recruit_info.group_id, List) of
        Info = #recruit_info{} ->
            NewList = lists:keystore(Type, #recruit_info.group_id, List, Info#recruit_info{stats = Stats}),
            Role#role{m_recruit = MRecruit#m_recruit{convert_list = NewList, convert_state = ConvertState}};
        false ->
            Role#role{m_recruit = MRecruit#m_recruit{convert_list = [#recruit_info{group_id = Type, stats = Stats} | List], convert_state = ConvertState}}
    end.

%% @doc 更新限制信息
update_limit_info(Id, Times, LimitInfo = #recruit_limit{info = Info}) when Id > 0 ->
    IdLimit = maps:get(Id, Info, #{}),
    NewInfo = Info#{Id => IdLimit#{last_hit_n => Times}},
    LimitInfo#recruit_limit{info = NewInfo};
update_limit_info(_Id, _Times, LimitInfo) -> LimitInfo.

convert_steps([], _RandList, _Role, Args) ->
    {ok, Args};
convert_steps([weight|T], RandList, _Role, Args = #{class_id := ClassId, old_bid := OldBid}) -> % 按权重抽取
    DoList1 = case RandList of
                 [_ | _] -> RandList;
                 _ -> recruit_high_data:convert_group_items(ClassId)
             end,
    DoList2 = [RandCfg || RandCfg = #{bid := BidT} <- DoList1, BidT =/= OldBid],
    case maps_util:rand(DoList2, weight) of
        #{bid := Bid, id := Id} ->
            convert_steps(T, RandList, _Role, Args#{new_bid => Bid, convert_id => Id});
        _ ->
            {false, ?T("没有可以匹配的英雄置换")}
    end;
convert_steps([must_not_in_m_times | T], RandList, _Role, Args = #{cur_times := CurTimes}) -> % M次以内必不出
    NewRandList = [Cfg || Cfg = #{must_not_in_m_times := N} <- RandList, N =:= 0 orelse CurTimes > N],
    convert_steps(T, NewRandList, _Role, Args);
convert_steps([hit_must_not_after_m_times | T], RandList, _Role, Args = #{cur_times := CurTimes, limit_info := #recruit_limit{info = LimitInfo}}) -> % 抽中后，M次以内必不出
    Fun = fun(#{id := Id, hit_must_not_after_m_times := N}) when N > 0 ->
            IdLimit = maps:get(Id, LimitInfo, #{}),
            HitN = maps:get(last_hit_n, IdLimit, 0),
            N < CurTimes - HitN;
        (_) -> true
    end,
    NewRandList = lists:filter(Fun, RandList),
    convert_steps(T, NewRandList, _Role, Args);
convert_steps(Step, _RandList, Role, Args) ->
    ?ERR("[~ts]未知的召唤随机过程步骤[Step:~w][Args:~w]", [Role#role.name, Step, Args]),
    {false, ?T("未知的随机步骤")}.

%% 推送置换更新情况
-spec push_info(#role{}) -> ok.
push_info(Role = #role{m_recruit = #m_recruit{convert_state = List}, partner_bag = #partner_bag{partner_list = PList}}) ->
    {PartnerId, NewBid} =
        case List of
            [{PartnerIdT, NewBidT} | _] -> {PartnerIdT, NewBidT};
            _ -> {0, 0}
        end,
    LockPList = [PId ||#partner{id = PId, star = Star}  <- PList, Star == 4 orelse Star == 5, check_ids(Role, PId, ?partner_lock_type_1) =/= true],
    sys_conn:pack_send(23214, {PartnerId, NewBid, LockPList}),
    ok.

%% GM命令测试概率
gm_test_refresh(Role, _PartnerBid, Num, Result) when Num =< 0->
    {Role, Result};
gm_test_refresh(Role = #role{id = RoleId}, PartnerBid, Num, Result) ->
    case partner_data:get_base(PartnerBid) of
        #partner_base_data{camp_type = Type, init_star = Star} ->
            Fun = fun(#{new_bid := NewBid, convert_id := ConvertId}, {BidL, ClassL}) ->
                {_, Num1} = list_util:keyfind(NewBid, 1, BidL, {NewBid, 0}),
                {_, Num2} = list_util:keyfind(ConvertId, 1, ClassL, {ConvertId, 0}),
                NewBidL = lists:keystore(NewBid, 1, BidL, {NewBid, Num1 + 1}),
                NewClassL = lists:keystore(ConvertId, 1, ClassL, {ConvertId, Num2 + 1}),
                {NewBidL, NewClassL}
            end,
            RandClassL = recruit_high_data:rand_convert_class({Type, Star}),
            {ClassId, _} = util:rand_list(RandClassL, 2),
            RandList = recruit_high_data:convert_group_items(ClassId),
            LimitInfo = limit_info({RoleId, Type}),
            Stats = stats(Type, Role),
            DrawTimes = maps:get(draw_times, Stats, 0),
            CurDrawTimes = DrawTimes + 1,
            Args = #{class_id => ClassId, cur_times => CurDrawTimes, limit_info => LimitInfo, old_bid => PartnerBid},
            Steps = [must_not_in_m_times, hit_must_not_after_m_times, weight],
            case convert_steps(Steps, RandList, Role, Args) of
                {ok, Rewards = #{convert_id := ConvertId}} ->
                    NStats = Stats#{draw_times => CurDrawTimes},
                    NewRole = update_stats(Type, NStats, [], Role),
                    NewLimitInfo = update_limit_info(ConvertId, CurDrawTimes, LimitInfo),
                    recruit_mgr:save(NewLimitInfo),
                    NewResult = lists:foldl(Fun, Result, [Rewards]),
                    gm_test_refresh(NewRole, PartnerBid, Num-1, NewResult);
                {false, Msg} -> {false, Msg}
            end;
        _ ->
            {false, ?T("该伙伴不适合置换")}
    end.
