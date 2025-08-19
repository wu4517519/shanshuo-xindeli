%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2016, liwl
%%% @doc
%%% 资产数据结构
%%% @end
%%% Created : 14 Dec 2016 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 资产配置宏定义
-include("game_assets.hrl").

%% 资产版本号
-define(assets_ver, 15).

%% 各数值上限（数据库数值上限：21亿)
-define(MAX_GOLD, 100000000).
-define(MAX_COIN, 100000000).
-define(MAX_COIN_BIND, 100000000).

%% 角色资产类属性
-record(assets, {
    ver = -1 
    , exp = 0               %% 角色经验
    , coin = 0              %% 铜钱
    , silver_coin = 0       %% 银币
    , gold = 0              %% 蓝钻(充值）
    , red_gold = 0          %% 红钻
    , gold_acc = 0          %% 累计充值元宝
    , vip_exp = 0           %% VIP经验
    , energy = 0            %% 体力值
    , energy_max = 0        %% 体力值上限
    , energy_time = 0       %% 体力值恢复时间
    , activity = 0          %% 活跃度
    , guild = 0             %% 帮贡
    , arena_cent = 0        %% 竞技场积分
    , hero_soul = 0         %% 神格
    , feat_point = 0        %% 成就点
    , triple_rebate = 0     %% 充值三倍返利经验
    , friend_point = 0      %% 友情点
    , boss_point = 0        %% BOSS积分
    , star_hun = 0          %% 星魂
    , star_point = 0        %% 探宝积分/原星灵积分变更为探宝积分(2018/12/21)
    , arena_guesscent = 0   %% 竞猜积分
    , sky_coin = 0          %% 天梯积分
    , hero_exp = 0          %% 英雄经验池
    , recruit_hero = 0      %% 召唤积分
    , recruithigh_hero = 0  %% 先知结晶
    , expedition_medal = 0  %% 远征勋章
    , elite_coin = 0        %% 精英之徽
    , holy_eqm_coin = 0     %% 神装碎片
    , skin_debris = 0       %% 皮肤碎片
    , cluster_coin = 0      %% 竞技声望
    , home_coin = 0         %% 家园币
    , hallow_refine = 0     %% 烈阳晶石(神器重铸材料)
    , cluster_guess_cent = 0     %% 冠军币
    , feather_exchange = 0     %% 圣羽
    , brave_symbol = 0     %% 勇者凭证
    , peak_guess_cent = 0     %% 巅峰币
    , hero_soul_coin = 0     %% 英魂之心
    , acc_recruit_hero = 0   %% 累计召唤积分(不消耗)
    , predict_point = 0   %% 星命卡牌
}).
