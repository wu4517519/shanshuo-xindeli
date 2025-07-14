%%----------------------------------------------------
%% 英雄共鸣
%%
%% @author 
%%----------------------------------------------------
-module(partner_resonate).
-export([
    push_base_info/1
    ,push_all_skills/1
    ,partner_resonate/3
    ,calc_resonate_partner_power/3
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("resonate.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("var.hrl").





%% 基础信息
push_base_info(Role) ->
    TargetStar = case check_can_resonate(Role) of
                     true -> calc_target_star(Role);
                     _ -> 0
                 end,
    ResonateNum = max(0, resonate_data:get_const(empowerment_day_limit) - var:get_var(Role, day, ?var_day_partner_resonate_mum, 0)),
    sys_conn:pack_send(26420, {TargetStar, ResonateNum}),
    ok.

%% 所有已学习的技能
push_all_skills(Role) ->
    DowerSkills0 = all_dower_skill(Role),
    DowerSkill = list_util:filter_replicat(DowerSkills0),
    sys_conn:pack_send(26422, {DowerSkill}),
    ok.

%% 共鸣赋能
-spec partner_resonate(#role{}, pos_integer(), list()) -> {ok, #role{}} | {false, bitstring()}.
partner_resonate(Role = #role{item_next_id = NextId, m_resonate = #m_resonate{cystal_lev = CystalLev}, partner_bag = PB = #partner_bag{partner_list = PartnerList}}, PartnerId, SkillIds) ->
    case check_can_resonate(Role) of
        true ->
            case partner_lib:get_partner(Role, PartnerId) of
                #partner{end_time = EndTime} when EndTime =/= 0 ->
                    {false, ?T("赋能英雄不可重新赋能")};
                #partner{bid = Bid, star = OldStar, use_skin = Skin} ->
                    TargetStar = calc_target_star(Role),
                    MaxStar = partner:max_star(Bid),
                    ResonateNum = var:get_var(Role, day, ?var_day_partner_resonate_mum, 0),
                    RestResonateNum = max(0, resonate_data:get_const(empowerment_day_limit) - ResonateNum),
                    if
                        RestResonateNum =< 0 -> {false, ?T("今日已达到可赋能上限")};
                        MaxStar < 6 -> {false, ?T("该英雄不能赋能")};
                        TargetStar < 6 -> {false, ?T("目标星级不能赋能")}; %% 赋能的星级在6星以上
                        TargetStar > MaxStar -> {false, util:fbin(?T("该英雄无法升至~w星"), [TargetStar])};
                        OldStar >= TargetStar -> {false, util:fbin(?T("英雄星级需小于~w星"), [TargetStar])};
                        true ->
                            case resonate_data:get_star_resonate_loss(TargetStar) of
                                {Loss1, Loss2} ->
                                    Loss = format:val_to_loss(Loss2 ++ Loss1 , partner_resonate),
                                    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg};
                                        {ok, Role1, _} ->
                                            AllSkills = all_dower_skill(Role1),
                                            case check_learn_skill(SkillIds, TargetStar, AllSkills, []) of
                                                DowerSkills when is_list(DowerSkills) ->
                                                    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                                                    MaxLev = partner_data:get_star_max_lev({Bid, TargetStar}),
                                                    %% 水晶大于340级，赋能获得的英雄等级为当前水晶等级
                                                    NewLev = case CystalLev > resonate_data:get_const(cystal_pre_lev_limit) of
                                                                 true ->
                                                                     max(MaxLev, CystalLev);
                                                                 _ ->
                                                                     MaxLev
                                                             end,
                                                    Partner1 = #partner{} = partner:init_partner(Role1, BaseData, NextId, NewLev, TargetStar),
                                                    MaxBreakLev = 6,  %% 赋能会在6星以上，所以进阶阶数为6
                                                    NewPartner = partner_lib:calc_attr(Role1, Partner1#partner{break_lev = MaxBreakLev, dower_skill = DowerSkills, use_skin = Skin, end_time = date:unixtime() + ?minu_s(resonate_data:get_const(empowerment_span))}),
                                                    NewPartnerList = [NewPartner | PartnerList],
                                                    NewPB = PB#partner_bag{partner_list = NewPartnerList},
                                                    Role2 = Role1#role{item_next_id = NextId + 1, partner_bag = NewPB},
                                                    Role3 = var:set_var(Role2, day, ?var_day_partner_resonate_mum, ResonateNum + 1),
                                                    NewRole = partner:set_overdue_timer(Role3),
                                                    partner:push_new_partner(NewRole, [NewPartner]),
                                                    sys_conn:pack_send(26424, {NextId}),
                                                    push_base_info(NewRole),
                                                    log:log_gain(Loss, Role, NewRole, ?LS("英雄共鸣"), util:fbin("赋能英雄Bid:~w, 星级:~w, 技能:~w, id:~w", [Bid, TargetStar, SkillIds, NextId])),
                                                    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("英雄共鸣")}),
                                                    {ok, NewRole};
                                                {false, Msg} ->
                                                    {false, Msg}
                                            end
                                    end;
                                _ ->
                                    {false, ?T("该星级无法进行赋能")}
                            end
                    end;
                _ ->
                    {false, ?T("选择的赋能英雄不存在")}
            end;
        _ ->
            {false, ?T("不满足赋能条件")}
    end.

check_can_resonate(Role = #role{m_resonate = #m_resonate{list = List}}) ->
    Fun = fun({_, PartnerId}) ->
            case partner_lib:get_partner(Role, PartnerId) of
                #partner{} -> true;
                _ -> false
            end
        end,
    Flag = lists:all(Fun, List),
    MaxStar = var:get_var(Role, other, ?var_other_resonate_max_star, 0),
    CondStar = resonate_data:get_const(empowerment_condition),
    Flag andalso MaxStar >= CondStar.  %% 所有英雄都存在并且总星数大于配置数

check_learn_skill([], _, _, DowerSkill) ->
    DowerSkill;
check_learn_skill([{Pos, SkillId} | Other], TargetStar, AllSkills, DowerSkill) ->
    case partner_skill_data:get_pos_limit(Pos) of
        {star, NeedStar} when TargetStar >= NeedStar ->
            case lists:keymember(Pos, 1, DowerSkill) of
                true ->
                    {false, ?T("该天赋位已赋能技能，不能重复赋能")};
                _ ->
                    Group = skill_lib:skill_group(SkillId),
                    Groups = [skill_lib:skill_group(IdT) || {_, IdT} <- DowerSkill],
                    case lists:member(Group, Groups) of
                        true ->
                            {false, ?T("该英雄已赋能同类技能")};
                        _ ->
                            case partner_skill_data:get_skill_limit_career(SkillId) of
                                [_ | _] ->
                                    {false, ?T("觉醒技能不能被学习")};
                                _ ->
                                    case lists:member(SkillId, AllSkills) of
                                        false ->
                                            {false, ?T("未拥有该技能，无法赋能")};
                                        _ ->
                                            NewDowerSkill = lists:keystore(Pos, 1, DowerSkill, {Pos, SkillId}),
                                            check_learn_skill(Other, TargetStar, AllSkills, NewDowerSkill)
                                    end
                            end
                    end
            end;
        _ ->
            {false, ?T("英雄未达到该天赋位开启条件")}
    end.

%% 取历史最大总星数计算
calc_target_star(Role = #role{m_resonate = #m_resonate{list = List}}) ->
    AllStar = var:get_var(Role, other, ?var_other_resonate_max_star, 0),
    util:ufloor(AllStar / length(resonate_data:get_all_pos())).  %% 根据平均星数向下取整

all_dower_skill(#role{partner_bag = #partner_bag{partner_list = PList}}) ->
    lists:flatten([[SkillT || {_, SkillT} <- DowerSkillT] || #partner{dower_skill = DowerSkillT} <- PList]).

%% 共鸣赋能
-spec calc_resonate_partner_power(#role{}, pos_integer(), list()) -> {ok, pos_integer()} | {false, bitstring()}.
calc_resonate_partner_power(Role = #role{item_next_id = NextId}, PartnerId, SkillIds) ->
    case check_can_resonate(Role) of
        true ->
            case partner_lib:get_partner(Role, PartnerId) of
                #partner{bid = Bid, star = OldStar} ->
                    TargetStar = calc_target_star(Role),
                    MaxStar = partner:max_star(Bid),
                    if
                        MaxStar < 6 -> {false, ?T("该英雄不能赋能")};
                        TargetStar < 6 -> {false, ?T("目标星级不能赋能")}; %% 赋能的星级在6星以上
                        TargetStar > MaxStar -> {false, util:fbin(?T("该英雄无法升至~w星"), [TargetStar])};
                        OldStar >= TargetStar -> {false, util:fbin(?T("英雄星级需小于~w星"), [TargetStar])};
                        true ->
                            AllSkills = all_dower_skill(Role),
                            case check_learn_skill(SkillIds, TargetStar, AllSkills, []) of
                                DowerSkills when is_list(DowerSkills) ->
                                    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                                    MaxLev = partner_data:get_star_max_lev({Bid, TargetStar}),
                                    Partner1 = #partner{} = partner:init_partner(Role, BaseData, NextId, MaxLev, TargetStar),
                                    MaxBreakLev = 6,  %% 赋能会在6星以上，所以进阶阶数为6
                                    #partner{power = Power} = partner_lib:calc_attr(Role, Partner1#partner{break_lev = MaxBreakLev, dower_skill = DowerSkills}),
                                    {ok, Power};
                                {false, Msg} ->
                                    {false, Msg}
                            end
                    end;
                _ ->
                    {false, ?T("选择的赋能英雄不存在")}
            end;
        _ ->
            {false, ?T("不满足赋能条件")}
    end.