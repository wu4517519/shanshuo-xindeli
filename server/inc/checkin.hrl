%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 签到
%%% @end
%%% Created : 10 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(checkin_ver, 1).
-define(energy_ver, 1).

%% 签到状态
-define(checkin_status_none, 0).                % 未领取
-define(checkin_status_gain, 1).                % 已领取正常奖励
-define(checkin_status_charge_gain, 2).         % 已领取充值奖励

%% 奖励获取类型
-define(checkin_gain_normal, 1).                % 直接获取
-define(checkin_gain_mail, 2).                  % 邮件获取

%% 体力状态
-define(energy_status_reward, 0).               % 可领取
-define(energy_status_gain, 1).                 % 已领取
-define(energy_status_loss, 2).                 % 可补领
-define(energy_status_close, 3).                % 关闭

%% 签到数据
-record(m_checkin, {
            %% 版本号
            ver = ?checkin_ver
            %% 上次签到时间
            , last_time = 0
            %% 签到天数
            , day = 0
            %% 签到状态
            , status = ?checkin_status_none
           }
       ).

%% 签到数据
-record(checkin_data, {
            %% 月份
            month = 0
            %% 签到天数
            , day = 0
            %% 奖励获取类型
            , gain_reward = ?checkin_gain_normal
            %% 签到奖励
            , rewards = []
           }
       ).

%% 体力领取数据
-record(m_energy, {
            %% 下次领取时间
            ver = ?energy_ver
            %% 奖励获取类型
            , next_time = 0
            %% 下次类型
            , netx_type = 0
           }
       ).
